import 'dart:ui' show PlatformDispatcher;

import 'package:intl/intl.dart' show DateFormat;
import 'package:compendium_core/compendium_core.dart';
import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart' show LayoutCallback;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/user_figures_scope.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/capitalize_figures_scope.dart';
import 'package:compendium_app/src/data/check_choreography_scope.dart';
import 'package:compendium_app/src/data/choreography_check.dart';
import 'package:compendium_rubric/compendium_rubric.dart'
    show FigureDidNotFit, verifyDance;
import 'package:compendium_app/src/data/dance_reimport.dart';
import 'package:compendium_app/src/data/dance_share_fields_scope.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/require_performed_for_history_scope.dart';
import 'package:compendium_app/src/export/dance_share_bundle.dart';
import 'package:compendium_app/src/export/json_export.dart';
import 'package:compendium_app/src/export/share_file.dart';
import 'package:compendium_app/src/search/dance_detail_data.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/widgets/dance_code_view.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_app/src/screens/program_summary_screen.dart';
import 'package:compendium_app/src/widgets/dance_export_menu.dart'
    show PdfLayouter, ShareInvoker;
import 'package:compendium_app/src/widgets/figure_table.dart';
import 'package:compendium_app/src/widgets/program_status_chip.dart';

import 'support/program_template_seed.dart';
import 'support/dance_detail_actions.dart';
import 'support/fake_url_launcher.dart';
import 'support/pdf_probe.dart';
import 'support/test_repositories.dart';
import 'support/fab_clearance.dart';
import 'support/real_fonts.dart';
import 'support/l10n_harness.dart';
import 'figures_support.dart';

final _now = DateTime.utc(2026, 1, 1);

/// A re-import target with no credit, for previews that need none.
DanceDetailData _noCredit() => DanceDetailData(
  dance: _dance(id: 'target'),
  authorNames: const [],
  tagNames: const [],
  customFields: const [],
  relatedDanceTitles: const {},
  sourcesById: const {},
  crossRefLinker: DanceTitleLinker.build(const [], excludeId: 'target'),
);

Dance _dance({
  required String id,
  String title = 'Test Dance',
  List<String> authorIds = const [],
  List<String> tagIds = const [],
  List<Figure> figures = const [],
  List<DanceLink> links = const [],
  DanceStatus status = DanceStatus.active,
  String hook = '',
  String callingNotes = '',
  String walkthrough = '',
  bool mixer = false,
  Provenance? provenance,
}) => Dance(
  id: id,
  title: title,
  authorIds: authorIds,
  tagIds: tagIds,
  figures: figures,
  links: links,
  status: status,
  hook: hook,
  callingNotes: callingNotes,
  walkthrough: walkthrough,
  mixer: mixer,
  provenance: provenance,
  createdAt: _now,
  updatedAt: _now,
);

Future<ValueNotifier<bool>> _pumpDetail(
  WidgetTester tester,
  CompendiumRepositories repos,
  String danceId, {
  Dialect? activeDialect,
  DialectsByForm? dialects,
  bool? canonicalFigureText = true,
  bool requirePerformedForHistory = false,
  Size surfaceSize = const Size(1200, 2400),
  DialectLibraryController? dialectLibrary,
  JsonExportDelivery? jsonExportDelivery,
  ShareInvoker? shareInvoker,
  PdfLayouter? pdfLayouter,
  bool readOnly = false,
  Future<void> Function(DanceDetailData detail)? onReimport,
  Set<DanceShareField>? shareFields,
  UserFiguresController? userFigures,
  bool pushed = false,
  bool? checkChoreography,
  bool? capitalizeFigures,
  ThemeData? theme,
  Locale? locale,
}) async {
  if (canonicalFigureText != null) {
    await repos.settings.set(kCanonicalFigureTextKey, canonicalFigureText);
  }
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<DialectsByForm>(
    dialects ?? DialectsByForm.all(activeDialect ?? Dialect.larksRobins),
  );
  addTearDown(notifier.dispose);
  final requirePerformedNotifier = ValueNotifier<bool>(
    requirePerformedForHistory,
  );
  addTearDown(requirePerformedNotifier.dispose);
  Widget withUserFigures(Widget child) => userFigures == null
      ? child
      : UserFiguresScope(controller: userFigures, child: child);
  Widget withLibrary(Widget child) => dialectLibrary == null
      ? child
      : DialectLibraryScope(
          libraries: DialectLibraries.withContra(dialectLibrary),
          child: child,
        );
  // Issue #1434 review finding: without mounting this scope explicitly, every
  // test in this file exercises only DanceShareFieldsScope's *default*
  // value — indistinguishable from the wiring being absent entirely. Callers
  // that care pass a non-default shareFields set.
  Widget withShareFields(Widget child) => shareFields == null
      ? child
      : DanceShareFieldsScope(
          notifier: ValueNotifier(shareFields),
          child: child,
        );
  final checkChoreographyNotifier = ValueNotifier<bool>(
    checkChoreography ?? false,
  );
  addTearDown(checkChoreographyNotifier.dispose);
  final capitalizeNotifier = ValueNotifier<bool>(capitalizeFigures ?? false);
  addTearDown(capitalizeNotifier.dispose);
  Widget withCheckChoreography(Widget child) {
    final checked = checkChoreography == null
        ? child
        : CheckChoreographyScope(
            notifier: checkChoreographyNotifier,
            child: child,
          );
    return capitalizeFigures == null
        ? checked
        : CapitalizeFiguresScope(notifier: capitalizeNotifier, child: checked);
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      localizationsDelegates: testLocalizationsDelegates,
      locale: locale,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: withCheckChoreography(
          withUserFigures(
            withLibrary(
              withShareFields(
                ActiveDialectScope.byForm(
                  dialects: notifier,
                  child: RequirePerformedForHistoryScope(
                    notifier: requirePerformedNotifier,
                    child: child!,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      home: pushed
          ? Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  key: const ValueKey('open-detail'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DanceDetailScreen(danceId: danceId),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            )
          : DanceDetailScreen(
              danceId: danceId,
              jsonExportDelivery: jsonExportDelivery,
              shareInvoker: shareInvoker,
              pdfLayouter: pdfLayouter,
              readOnly: readOnly,
              onReimport: onReimport,
            ),
    ),
  );
  await tester.pumpAndSettle();
  if (pushed) {
    await tester.tap(find.byKey(const ValueKey('open-detail')));
    await tester.pumpAndSettle();
  }
  return requirePerformedNotifier;
}

/// The System date format (PLAT-12): the device locale's numeric date.
String _systemDate(DateTime d) =>
    DateFormat.yMd(PlatformDispatcher.instance.locale.toString()).format(d);

void main() {
  group('the experimental choreography check (#1031)', () {
    late ChoreographyCheckRunner realRunner;
    final checked = <String>[];
    setUp(() {
      realRunner = choreographyCheckRunner;
      checked.clear();
      // Inline, under fake time; recording which dances were checked.
      choreographyCheckRunner = (dance) {
        checked.add(dance.id);
        return checkChoreographyInline(dance);
      };
    });
    tearDown(() => choreographyCheckRunner = realRunner);

    final l10n = AppLocalizationsEn();
    // The check on a dance's details is a strip across the bottom of its
    // card (#3082); the editor's button is not shown here at all.
    final strip = find.byKey(const ValueKey('choreography-check-strip'));
    final chip = find.byKey(const ValueKey('choreography-check-chip'));
    // Any presentation of the check, running or answered: a button keyed as
    // the check's.
    final anyCheck = find.byWidgetPredicate(
      (widget) =>
          widget is ButtonStyleButton &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'choreography-check',
          ),
    );
    // The details card: the card the dance's title is in.
    Finder detailsCard() => find
        .ancestor(of: find.text('Chain Reel'), matching: find.byType(Card))
        .first;

    Dance contra({DanceForm form = DanceForm.contra}) =>
        _dance(id: 'd1', title: 'Chain Reel').copyWith(
          form: form,
          figures: [
            Figure(move: 'chain', params: const {'who': 'role2s', 'beats': 16}),
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 16},
            ),
          ],
        );

    testWidgets('is absent while the switch is off, and checks nothing', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(contra());
      await _pumpDetail(tester, repos, 'd1', checkChoreography: false);
      expect(anyCheck, findsNothing);
      expect(find.text(l10n.danceCheckRunning), findsNothing);
      expect(checked, isEmpty);
    });

    testWidgets('is absent with no scope above it (the default)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(contra());
      await _pumpDetail(tester, repos, 'd1');
      expect(anyCheck, findsNothing);
      expect(checked, isEmpty);
    });

    testWidgets('checks a contra dance and names its figures by part', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(contra());
      await _pumpDetail(tester, repos, 'd1', checkChoreography: true);
      expect(checked, ['d1']);
      expect(strip, findsOneWidget);

      await tester.tap(strip);
      await tester.pumpAndSettle();
      final sheet = find.byKey(const ValueKey('choreography-check-sheet'));
      expect(sheet, findsOneWidget);
      expect(
        find.descendant(
          of: sheet,
          matching: find.text(l10n.danceCheckExperimentalNote),
        ),
        findsOneWidget,
      );
      // The real check's own answer, whatever it is, is shown.
    });

    testWidgets('names a promenade it cannot dance with its note, not as free '
        'text', (tester) async {
      // Be My Valentine's B2, as The Caller's Box imports it.
      choreographyCheckRunner = (dance) async => verifyDance(dance);
      final repos = openTestRepositories();
      await repos.dances.create(
        contra().copyWith(
          figures: [
            Figure(
              move: 'promenade',
              params: const {
                'who': 'partners',
                'direction': 'clockwise',
                'beats': 6,
              },
              note: '*around* the major set',
              progression: true,
            ),
          ],
          provenance: Provenance(
            source: ProvenanceSource.callersbox,
            importedAt: DateTime.utc(2026),
          ),
        ),
      );
      await _pumpDetail(tester, repos, 'd1', checkChoreography: true);
      await tester.tap(strip);
      await tester.pumpAndSettle();
      final texts = [
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('choreography-check-sheet')),
            matching: find.byType(Text),
          ),
        ))
          text.data ?? '',
      ];
      expect(texts, contains(l10n.danceCheckNotYetFigureBody));
      expect(
        texts,
        contains(
          'A1: partner promenade clockwise across\naround the major set',
        ),
      );
    });

    testWidgets('names a free-text figure in its own words, unmarked', (
      tester,
    ) async {
      choreographyCheckRunner = (dance) async => verifyDance(dance);
      final repos = openTestRepositories();
      await repos.dances.create(
        contra().copyWith(
          figures: [
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 16},
            ),
            Figure(
              move: 'custom',
              params: const {'text': 'do *that* thing', 'beats': 16},
            ),
          ],
        ),
      );
      await _pumpDetail(tester, repos, 'd1', checkChoreography: true);
      await tester.tap(strip);
      await tester.pumpAndSettle();
      final sheet = find.byKey(const ValueKey('choreography-check-sheet'));
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet(l10n.danceCheckFreeTextFigureBody), findsOneWidget);
      expect(inSheet('A2: do that thing'), findsOneWidget);
    });

    testWidgets('tells a dance with no progression that the check only '
        'handles dances that progress', (tester) async {
      choreographyCheckRunner = (dance) async => verifyDance(dance);
      final repos = openTestRepositories();
      await repos.dances.create(
        contra().copyWith(
          progression: Progression.none,
          figures: [
            // Marked as the progression all the same: the dance's own
            // Progression field is what the check goes by.
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 16},
              progression: true,
            ),
          ],
        ),
      );
      await _pumpDetail(tester, repos, 'd1', checkChoreography: true);
      await tester.tap(strip);
      await tester.pumpAndSettle();
      final sheet = find.byKey(const ValueKey('choreography-check-sheet'));
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet(l10n.danceCheckCannotCheckYet), findsOneWidget);
      expect(
        inSheet(l10n.danceCheckProgressionNoneBody(l10n.commonProgressionNone)),
        findsOneWidget,
      );
      expect(inSheet(l10n.danceCheckNotYetDanceBody), findsNothing);
      expect(inSheet(l10n.danceCheckNoProgressionBody), findsNothing);
    });

    testWidgets('drops the marks of free text inside a sequence too', (
      tester,
    ) async {
      choreographyCheckRunner = (dance) async => verifyDance(dance);
      final repos = openTestRepositories();
      await repos.dances.create(
        contra().copyWith(
          figures: [
            Figure.sequence(
              figures: [
                Figure(move: 'swing', params: const {'who': 'partners'}),
                Figure(
                  move: 'custom',
                  params: const {'text': 'do *that* thing'},
                ),
              ],
              beats: 16,
            ),
          ],
        ),
      );
      await _pumpDetail(tester, repos, 'd1', checkChoreography: true);
      await tester.tap(strip);
      await tester.pumpAndSettle();
      final sheet = find.byKey(const ValueKey('choreography-check-sheet'));
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('A1: partner swing and do that thing'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('is a strip across the bottom of the details card, and '
        'nothing under the Figures heading', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        contra().copyWith(
          hook: 'A smooth one',
          status: DanceStatus.deprecated,
          provenance: Provenance(
            source: ProvenanceSource.callersbox,
            importedAt: DateTime.utc(2026),
          ),
        ),
      );
      await _pumpDetail(tester, repos, 'd1', checkChoreography: true);
      expect(strip, findsOneWidget);
      expect(chip, findsNothing);
      // The only check on the page is the strip, in the details card.
      expect(anyCheck, findsOneWidget);
      final card = detailsCard();
      expect(find.descendant(of: card, matching: strip), findsOneWidget);
      // Edge to edge, the card's last child: below the hook, the status
      // banner and the provenance line, at the card's bottom.
      final cardRect = tester.getRect(
        find.descendant(of: card, matching: find.byType(Material)).first,
      );
      final stripRect = tester.getRect(
        find.ancestor(of: strip, matching: find.byType(DecoratedBox)).first,
      );
      expect(stripRect.left, cardRect.left);
      expect(stripRect.right, cardRect.right);
      expect(stripRect.bottom, cardRect.bottom);
      for (final above in [
        find.text('A smooth one'),
        find.text('Chain Reel'),
      ]) {
        expect(tester.getRect(above).bottom, lessThanOrEqualTo(stripRect.top));
      }
      // Its tint stops at the card's rounded corners.
      expect(tester.widget<Card>(card).clipBehavior, Clip.antiAlias);
      // Above the Figures heading, not under it.
      expect(
        stripRect.bottom,
        lessThan(tester.getRect(find.text(l10n.danceSectionFigures)).top),
      );
    });

    for (final capitalize in [false, true]) {
      testWidgets('names the figure the check points to by its part, as the '
          'table words it (capitals ${capitalize ? 'on' : 'off'})', (
        tester,
      ) async {
        choreographyCheckRunner = (dance) async {
          checked.add(dance.id);
          return const FigureDidNotFit(1);
        };
        final repos = openTestRepositories();
        await repos.dances.create(contra());
        await _pumpDetail(
          tester,
          repos,
          'd1',
          checkChoreography: true,
          capitalizeFigures: capitalize,
        );
        await tester.tap(strip);
        await tester.pumpAndSettle();
        final sheet = find.byKey(const ValueKey('choreography-check-sheet'));
        final named = tester
            .widgetList<Text>(
              find.descendant(of: sheet, matching: find.byType(Text)),
            )
            .map((text) => text.data!)
            .where((text) => text.startsWith('A2: '))
            .toList();
        expect(named, hasLength(1));
        expect(named.single.toLowerCase(), contains('swing'));
        expect(
          named.single.substring(4).startsWith(RegExp('[A-Z]')),
          capitalize,
        );
        // As the figure table words it.
        expect(
          find.descendant(
            of: find.byType(FigureTable),
            matching: find.text(named.single.substring(4)),
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('the status banner on the details card draws its icon for '
        'the card tier, as the strip does', (tester) async {
      // Everforest Light's Broken token clears 3:1 on its tint over the canvas
      // but not quite over the card (surfaceContainer), where the banner sits.
      final theme = AppTheme.fromScheme(
        AppThemeSelection.everforestLight.scheme!,
      );
      final scheme = theme.colorScheme;
      final token = theme.extension<AppThemeExtension>()!.statusBroken;
      final onCard = AppThemeExtension.statusIconColor(
        token,
        scheme,
        onContainer: true,
      );
      // Precondition: the card tier moves this icon.
      expect(onCard, isNot(AppThemeExtension.statusIconColor(token, scheme)));
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Chain Reel', status: DanceStatus.broken),
      );
      await _pumpDetail(tester, repos, 'd1', theme: theme);
      final icon = tester.widget<Icon>(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Chain Reel'),
                matching: find.byType(Card),
              )
              .first,
          matching: find.byIcon(Icons.report_problem_outlined),
        ),
      );
      expect(icon.color, onCard);
      expect(
        Wcag.contrastRatio(
          icon.color!,
          Color.alphaBlend(
            token.withValues(alpha: AppThemeExtension.statusTintAlpha),
            scheme.surfaceContainer,
          ),
        ),
        greaterThanOrEqualTo(Wcag.aaNonText),
      );
    });

    for (final form in [DanceForm.ecd, DanceForm.square]) {
      testWidgets('is absent on a ${form.name} dance', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(contra(form: form));
        await _pumpDetail(tester, repos, 'd1', checkChoreography: true);
        expect(anyCheck, findsNothing);
        expect(checked, isEmpty);
      });
    }
  });

  // Pin the platform seam so these tests do not depend on the host OS.
  final realBundleShareUnsupported = isBundleShareUnsupported;
  setUp(() => isBundleShareUnsupported = () => false);
  tearDown(() => isBundleShareUnsupported = realBundleShareUnsupported);

  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders header: title, authors, hook, tags', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'c1', name: 'Gene Hubert'),
    );
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Midwest Folklore',
        authorIds: ['c1'],
        tagIds: ['t1'],
        hook: 'a lovely hook',
      ),
    );

    await _pumpDetail(tester, repos, 'd1');

    expect(find.text('Midwest Folklore'), findsOneWidget);
    expect(find.text('Gene Hubert'), findsOneWidget);
    expect(find.text('a lovely hook'), findsOneWidget);
    expect(find.text('smooth'), findsOneWidget);
  });

  testWidgets('the tag row folds onto one line with "+N more", which opens '
      'it in place, as a Collection row does (#3120 P1)', (tester) async {
    final repos = openTestRepositories();
    const names = ['smooth', 'beginner friendly', 'gender-free', 'Becket'];
    for (var i = 0; i < names.length; i++) {
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't$i', name: names[i]));
    }
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Folded Tags',
        tagIds: [for (var i = 0; i < names.length; i++) 't$i'],
      ),
    );

    await _pumpDetail(tester, repos, 'd1', surfaceSize: const Size(360, 1600));

    final more = find.byKey(const ValueKey('dance-row-more-d1'));
    expect(more, findsOneWidget);
    // The first tag stays; what does not fit is behind "+N more".
    expect(find.text('smooth'), findsOneWidget);
    final hidden = names.where((n) => find.text(n).evaluate().isEmpty).length;
    expect(hidden, greaterThan(0));
    expect(find.text('+$hidden more'), findsOneWidget);
    // Read as one control, naming the dance and what it hides.
    expect(
      tester.getSemantics(more).label,
      allOf(contains('Folded Tags'), contains('Show $hidden more')),
    );

    await tester.tap(more);
    await tester.pumpAndSettle();
    for (final name in names) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    await tester.tap(find.byKey(const ValueKey('dance-row-less-d1')));
    await tester.pumpAndSettle();
    expect(more, findsOneWidget);
  });

  testWidgets('a use of a figure of your own shows its figure\'s current '
      'wording, and follows an edit (#1023)', (tester) async {
    final repos = openTestRepositories();
    UserGlossaryEntry zoom(String template) => UserGlossaryEntry(
      id: 'zoom-id',
      kindName: UserGlossaryEntryKind.customFigure.name,
      name: 'zoom',
      definition: 'A zoom.',
      description: 'Fast.',
      payload: {
        'template': template,
        'defaultBeats': 8,
        'params': [
          {'key': 'who', 'kind': 'dancerSet'},
        ],
      },
      createdAt: _now,
    );
    await repos.userGlossary.upsert(zoom('{who} {move} around'));
    await repos.dances.create(
      _dance(id: 'd1', title: 'Zoom Reel').copyWith(
        figures: [
          userFigureUseFigure(
            id: 'zoom-id',
            args: const {'who': 'role1s'},
            text: 'a stale stored line',
          ),
        ],
      ),
    );
    final userFigures = UserFiguresController(repos.userGlossary);
    addTearDown(userFigures.dispose);
    // On the test's clock, so the glossary's changes reach the controller as
    // the test pumps.
    unawaited(userFigures.start());

    await _pumpDetail(tester, repos, 'd1', userFigures: userFigures);
    expect(find.textContaining('larks zoom around'), findsWidgets);
    expect(find.textContaining('a stale stored line'), findsNothing);

    await tester.runAsync(
      () => repos.userGlossary.upsert(zoom('{who} {move} twice')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('larks zoom twice'), findsWidgets);
  });

  testWidgets('a dance file carries the figures of your own the dance uses, '
      'without your notes (#1023)', (tester) async {
    final repos = openTestRepositories();
    await repos.userGlossary.upsert(
      UserGlossaryEntry(
        id: 'zoom-id',
        kindName: UserGlossaryEntryKind.customFigure.name,
        name: 'zoom',
        definition: 'A zoom.',
        description: 'Fast.',
        notes: 'only mine',
        payload: const {
          'template': '{move}',
          'defaultBeats': 8,
          'params': <Object?>[],
        },
        createdAt: _now,
      ),
    );
    await repos.dances.create(
      _dance(id: 'd1', title: 'Zoom Reel').copyWith(
        figures: [
          userFigureUseFigure(id: 'zoom-id', args: const {}, text: 'zoom'),
        ],
      ),
    );
    final userFigures = UserFiguresController(repos.userGlossary);
    addTearDown(userFigures.dispose);
    unawaited(userFigures.start());
    String? savedJson;

    await _pumpDetail(
      tester,
      repos,
      'd1',
      surfaceSize: const Size(360, 800),
      userFigures: userFigures,
      jsonExportDelivery: JsonExportDelivery(
        choicePicker: (_) async => JsonExportChoice.save,
        saveInvoker: (json, fileName) async {
          savedJson = json;
          return JsonSaveResult(
            path: '/Documents/$fileName',
            fileName: fileName,
          );
        },
      ),
    );
    await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('overflow-share-dance-json')));
    await tester.pumpAndSettle();

    final archive = decodeArchive(savedJson!).archive;
    expect(archive.userFigures.map((f) => f.id), ['zoom-id']);
    expect(savedJson, isNot(contains('only mine')));
  });

  testWidgets('persisted read-only detail exposes only re-import', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Saved Dance'));
    var reimported = false;

    await _pumpDetail(
      tester,
      repos,
      'd1',
      readOnly: true,
      onReimport: (_) async => reimported = true,
    );

    expect(find.byKey(const ValueKey('reimport-dance')), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-dance')), findsNothing);
    expect(find.byKey(const ValueKey('duplicate-dance')), findsNothing);
    expect(find.byKey(const ValueKey('delete-dance')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('reimport-dance')));
    await tester.pumpAndSettle();
    expect(reimported, isTrue);
  });

  testWidgets('online read-only preview has no re-import action', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(notifier.dispose);
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: notifier, child: child!),
        ),
        home: DanceDetailScreen.readOnlyPreview(
          data: reimportPreviewData(_dance(id: 'online'), target: _noCredit()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('reimport-dance')), findsNothing);
  });

  testWidgets('persisted read-only detail exposes re-import at phone width', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1'));

    await _pumpDetail(
      tester,
      repos,
      'd1',
      surfaceSize: const Size(360, 800),
      readOnly: true,
      onReimport: (_) async {},
    );

    expect(find.byKey(const ValueKey('reimport-dance')), findsOneWidget);
    expect(find.byKey(const ValueKey('dance-actions-overflow')), findsNothing);
  });

  testWidgets('shows the mixer indicator when the dance is a mixer '
      '(issue #732)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'mix', mixer: true));

    await _pumpDetail(tester, repos, 'mix');
    expect(find.text('Mixer'), findsOneWidget);
  });

  testWidgets('hides the mixer indicator when the dance is not a mixer '
      '(issue #732)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'plain', mixer: false));

    await _pumpDetail(tester, repos, 'plain');
    expect(find.text('Mixer'), findsNothing);
  });

  group('credits with years', () {
    Future<CompendiumRepositories> withPeople() async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'a1', name: 'Pat Shaw'),
      );
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'i1', name: 'Cecil Sharp'),
      );
      return repos;
    }

    testWidgets('the authors carry the composed year and the interpreters '
        'their own line with the interpreted year', (tester) async {
      final repos = await withPeople();
      await repos.dances.create(
        _dance(id: 'credits', authorIds: ['a1']).copyWith(
          composedOn: PartialDate(1951, 3, 4),
          interpreterIds: ['i1'],
          interpretedOn: PartialDate(1916),
        ),
      );

      await _pumpDetail(tester, repos, 'credits');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dance-detail-authors')),
          matching: find.text('Pat Shaw (1951)'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dance-detail-interpreters')),
          matching: find.text('Interpreted by Cecil Sharp (1916)'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a year with no names still shows, labelled', (tester) async {
      final repos = await withPeople();
      await repos.dances.create(
        _dance(id: 'years-only').copyWith(
          composedOn: PartialDate(1651),
          interpretedOn: PartialDate(1916),
        ),
      );

      await _pumpDetail(tester, repos, 'years-only');
      expect(find.text('Composed 1651'), findsOneWidget);
      expect(find.text('Interpreted 1916'), findsOneWidget);
    });

    testWidgets('names with no years show as before, and no interpreter line '
        'without interpreters', (tester) async {
      final repos = await withPeople();
      await repos.dances.create(_dance(id: 'names-only', authorIds: ['a1']));

      await _pumpDetail(tester, repos, 'names-only');
      expect(find.text('Pat Shaw'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dance-detail-interpreters')),
        findsNothing,
      );
    });

    Future<String?> copyFromDetail(
      WidgetTester tester,
      CompendiumRepositories repos,
      String id, {
      Set<DanceShareField> shareFields = DanceShareField.allExceptTunes,
      bool narrow = false,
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
      await _pumpDetail(
        tester,
        repos,
        id,
        shareFields: shareFields,
        surfaceSize: narrow ? const Size(360, 800) : const Size(1200, 2400),
      );
      if (narrow) {
        // The phone layout's own overflow menu, a separate export path.
        await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('overflow-copy-dance')));
      } else {
        await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy dance'));
      }
      await tester.pumpAndSettle();
      return clipboardText;
    }

    Dance english() =>
        _dance(
          id: 'eng',
          title: 'Hole in the Wall',
          authorIds: ['a1'],
        ).copyWith(
          form: DanceForm.ecd,
          formation: const Formation(FormationShape.dupleMinor),
          composedOn: PartialDate(1951),
          interpreterIds: ['i1'],
          interpretedOn: PartialDate(1916),
          meter: '3/2',
          musicalKey: 'D minor',
          barnesReference: 'BI p. 63',
        );

    for (final narrow in [false, true]) {
      testWidgets('Copy dance carries the credit years, interpreters, meter, '
          'key and Barnes (${narrow ? 'phone' : 'wide'} layout)', (
        tester,
      ) async {
        final repos = await withPeople();
        await repos.dances.create(english());

        final text = await copyFromDetail(tester, repos, 'eng', narrow: narrow);
        expect(text, isNotNull);
        final lines = text!.split('\n');
        expect(lines, contains('Pat Shaw (1951)'));
        expect(lines, contains('Interpreted by Cecil Sharp (1916)'));
        expect(lines, contains('Meter: 3/2 · Key: D minor'));
        expect(lines, contains('Barnes: BI p. 63'));
      });
    }

    testWidgets('Copy dance leaves meter, key and Barnes off with their '
        'field', (tester) async {
      final repos = await withPeople();
      await repos.dances.create(english());

      final text = await copyFromDetail(
        tester,
        repos,
        'eng',
        shareFields: {...DanceShareField.allExceptTunes}
          ..remove(DanceShareField.music),
      );
      expect(text, contains('Pat Shaw (1951)'));
      expect(text, isNot(contains('Meter')));
      expect(text, isNot(contains('Barnes')));
    });

    // The page draws the marks as bold and underline; an export keeps the
    // text as written, marks and all (#3120 P9).
    testWidgets('Copy dance keeps emphasis marks as written', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'marks').copyWith(
          figures: [
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 8},
              note: 'swing *hard*',
            ),
            Figure(
              move: 'custom',
              params: const {'text': '_slowly_ forward', 'beats': 8},
            ),
          ],
        ),
      );
      final text = await copyFromDetail(tester, repos, 'marks');
      expect(text, contains('swing *hard*'));
      expect(text, contains('_slowly_ forward'));
    });
  });

  testWidgets('shows the meter and key in the header when they are set', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'tune').copyWith(meter: '6/8', musicalKey: 'G minor'),
    );

    await _pumpDetail(tester, repos, 'tune');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dance-detail-tune-details')),
        matching: find.text('Meter: 6/8 · Key: G minor'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows an English dance\'s tempo after the meter and key '
      '(#2969)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'tempo',
      ).copyWith(form: DanceForm.ecd, meter: '6/8', tempo: 112),
    );

    await _pumpDetail(tester, repos, 'tempo');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dance-detail-tune-details')),
        matching: find.text('Meter: 6/8 · Tempo: 112 BPM'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows a stated beats per bar after a meter that says '
      'otherwise, and not after one that says the same (#2970)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'counted',
      ).copyWith(form: DanceForm.ecd, meter: '4/4', beatsPerBar: 2),
    );
    await repos.dances.create(
      _dance(
        id: 'same',
      ).copyWith(form: DanceForm.ecd, meter: '2/2', beatsPerBar: 2),
    );

    await _pumpDetail(tester, repos, 'counted');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dance-detail-tune-details')),
        matching: find.text('Meter: 4/4 · Counted in 2'),
      ),
      findsOneWidget,
    );
    await _pumpDetail(tester, repos, 'same');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dance-detail-tune-details')),
        matching: find.text('Meter: 2/2'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows only the key when no meter is set', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'key-only').copyWith(meter: '  ', musicalKey: 'D'),
    );

    await _pumpDetail(tester, repos, 'key-only');
    expect(find.text('Key: D'), findsOneWidget);
    expect(find.textContaining('Meter:'), findsNothing);
  });

  testWidgets('renders a discouraged term in the meter or key canonically', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'gypsy-key').copyWith(musicalKey: 'Gypsy'),
    );

    await _pumpDetail(tester, repos, 'gypsy-key');
    expect(find.text('Key: Shoulder round'), findsOneWidget);
    expect(find.textContaining('Gypsy'), findsNothing);
  });

  testWidgets('has no tune details row when neither meter nor key is set', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'no-tune'));

    await _pumpDetail(tester, repos, 'no-tune');
    expect(
      find.byKey(const ValueKey('dance-detail-tune-details')),
      findsNothing,
    );
  });

  testWidgets('renders a canonical hook under the active dialect (#613)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        // Canonical storage (as written by the v17 migration / a save).
        hook: 'role1s and role2s balance the ring',
      ),
    );

    await _pumpDetail(tester, repos, 'd1');

    // Default Larks/Robins preset re-renders the canonical role tokens as the
    // reader's own terms; the raw tokens never leak to the UI.
    expect(find.text('larks and robins balance the ring'), findsOneWidget);
    expect(find.text('role1s and role2s balance the ring'), findsNothing);
  });

  group("Rachel Fifer's dances keep larks and robins", () {
    const note = ValueKey('role-terms-override-note');

    Future<void> pump(
      WidgetTester tester, {
      required String author,
      required Dialect dialect,
    }) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(Choreographer(id: 'c1', name: author));
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Renewed Joy',
          authorIds: ['c1'],
          hook: 'role1s and role2s balance the ring',
          figures: [
            Figure(move: 'allemande', params: const {'who': 'role1s'}),
          ],
        ),
      );
      await _pumpDetail(tester, repos, 'd1', activeDialect: dialect);
    }

    testWidgets('under another dialect, with a note saying why', (
      tester,
    ) async {
      await pump(tester, author: 'Rae Fifer', dialect: Dialect.leadsFollows);

      expect(find.text('larks and robins balance the ring'), findsOneWidget);
      expect(find.textContaining('leads'), findsNothing);
      expect(find.textContaining('follows'), findsNothing);
      expect(find.byKey(note), findsOneWidget);
      expect(
        find.text(AppLocalizationsEn().danceRoleTermsOverrideNote),
        findsOneWidget,
      );
    });

    testWidgets('no note when the dialect already says larks and robins', (
      tester,
    ) async {
      await pump(tester, author: 'Rachel Fifer', dialect: Dialect.larksRobins);

      expect(find.text('larks and robins balance the ring'), findsOneWidget);
      expect(find.byKey(note), findsNothing);
    });

    // Her dances also leave out a gendered move wording (question 35 of the
    // pre-release audit's decision sheet), but that sets no role term aside,
    // so it is no reason for the note.
    testWidgets('no note for a gendered wording alone', (tester) async {
      await pump(
        tester,
        author: 'Rachel Fifer',
        dialect: Dialect.larksRobins.copyWith(
          name: 'Mine',
          moves: const {'chain': 'ladies chain'},
        ),
      );

      expect(find.text('larks and robins balance the ring'), findsOneWidget);
      expect(find.byKey(note), findsNothing);
    });

    testWidgets("another choreographer's dance follows the dialect", (
      tester,
    ) async {
      await pump(tester, author: 'Gene Hubert', dialect: Dialect.leadsFollows);

      expect(find.text('leads and follows balance the ring'), findsOneWidget);
      expect(find.byKey(note), findsNothing);
    });
  });

  testWidgets('exposes a reachable export/share control on the app bar', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Midwest Folklore'));

    await _pumpDetail(tester, repos, 'd1');

    final menu = find.byKey(const ValueKey('dance-export-menu'));
    expect(menu, findsOneWidget);
    // Reachable to assistive tech: labeled button with a tap action (asserted
    // via the semantics tree, not onPressed != null).
    final semantics = tester.getSemantics(find.byTooltip('Export'));
    expect(
      semantics,
      isSemantics(tooltip: 'Export', isButton: true, hasTapAction: true),
    );

    // The menu opens and offers both file formats alongside the text actions.
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Share dance (text)'), findsOneWidget);
    expect(find.text('Share dance file'), findsOneWidget);
    expect(find.text('Copy dance'), findsOneWidget);
    expect(find.text('Export dance as JSON'), findsOneWidget);
    expect(find.text('Export / print PDF'), findsOneWidget);
  });

  testWidgets(
    'the wide export menu respects a deselected DanceShareFieldsScope field '
    '(issue #1434 review finding)',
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

      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c1', name: 'Gene Hubert'),
      );
      await repos.dances.create(
        _dance(id: 'd1', title: 'Midwest Folklore', authorIds: ['c1']),
      );

      await _pumpDetail(
        tester,
        repos,
        'd1',
        shareFields: {...DanceShareField.allExceptTunes}
          ..remove(DanceShareField.authors),
      );

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy dance'));
      await tester.pumpAndSettle();

      expect(clipboardText, isNotNull);
      expect(clipboardText, contains('Midwest Folklore'));
      expect(
        clipboardText,
        isNot(contains('Gene Hubert')),
        reason:
            'the wide DanceExportMenu must read the live DanceShareFieldsScope, '
            'not a hardcoded default — mutating out that pass-through must '
            'turn this red',
      );
    },
  );

  group('wide app bar', () {
    testWidgets(
      'keeps Perform (labelled), Share and Add to program visible and moves '
      'the rest into the overflow menu with Delete last',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Wide Dance'));

        await _pumpDetail(tester, repos, 'd1', onReimport: (_) async {});

        // Perform is a labelled button, not an icon-only action.
        final perform = find.byKey(const ValueKey('perform-dance'));
        expect(perform, findsOneWidget);
        expect(
          find.descendant(of: perform, matching: find.text('Perform')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('dance-export-menu')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('add-dance-to-program')),
          findsOneWidget,
        );

        // Duplicate, Re-import and Delete are not bar actions.
        for (final key in ['duplicate-dance', 'delete-dance']) {
          expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
        }

        await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
        await tester.pumpAndSettle();
        final duplicate = tester.getTopLeft(
          find.byKey(const ValueKey('duplicate-dance')),
        );
        final delete = tester.getTopLeft(
          find.byKey(const ValueKey('delete-dance')),
        );
        final reimport = tester.getTopLeft(
          find.byKey(const ValueKey('reimport-dance')),
        );
        // Delete is the last entry, below Re-import and Duplicate.
        expect(delete.dy, greaterThan(duplicate.dy));
        expect(delete.dy, greaterThan(reimport.dy));
        // Share items are not duplicated into the menu on a wide bar.
        expect(
          find.byKey(const ValueKey('overflow-share-dance')),
          findsNothing,
        );
      },
    );
  });

  testWidgets('wide app bar does not overflow at 2x text on a 600 px pane', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Wide Dance'));

    await _pumpDetail(tester, repos, 'd1', surfaceSize: const Size(600, 900));

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('perform-dance')), findsOneWidget);
  });

  group('narrow app bar', () {
    Future<DialectLibraryController> buildLibrary(
      CompendiumRepositories repos,
    ) async {
      await repos.ensureMigrated();
      final controller = DialectLibraryController(repos.settings);
      await controller.load();
      await controller.setActive(Dialect.larksRobins.name);
      addTearDown(controller.dispose);
      return controller;
    }

    testWidgets(
      'keeps primary actions one-tap and collapses the rest into an overflow '
      'menu without overflowing at a phone width',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
        final library = await buildLibrary(repos);

        await _pumpDetail(
          tester,
          repos,
          'd1',
          surfaceSize: const Size(360, 800),
          dialectLibrary: library,
        );

        // (a) No RenderFlex overflow at a 360dp phone width.
        expect(tester.takeException(), isNull);

        // Primary actions stay one-tap on the bar (Edit remains the FAB).
        expect(find.byKey(const ValueKey('perform-dance')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('add-dance-to-program')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('edit-dance')), findsOneWidget);

        // Secondary actions are not shown directly on the narrow bar, and the
        // wide-layout Export/dialect popup controls are not used in compact mode.
        expect(find.byKey(const ValueKey('duplicate-dance')), findsNothing);
        expect(find.byKey(const ValueKey('delete-dance')), findsNothing);
        expect(
          find.byKey(const ValueKey('overflow-share-dance')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('dance-export-menu')), findsNothing);
        expect(
          find.byKey(const ValueKey('dialect-quick-switch')),
          findsNothing,
        );

        // (b) The overflow menu exposes every secondary action as its own
        // first-class, activatable item (no nested popup menus).
        final overflow = find.byKey(const ValueKey('dance-actions-overflow'));
        expect(overflow, findsOneWidget);
        await tester.tap(overflow);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('duplicate-dance')), findsOneWidget);
        expect(find.byKey(const ValueKey('delete-dance')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('overflow-share-dance')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('overflow-copy-dance')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('overflow-share-dance-bundle')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('overflow-share-dance-json')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('overflow-export-pdf')),
          findsOneWidget,
        );
        // Each dialect in the library is offered as a checkable entry.
        expect(
          find.byKey(
            ValueKey('dialect-quick-switch-${Dialect.larksRobins.name}'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            ValueKey('dialect-quick-switch-${Dialect.leadsFollows.name}'),
          ),
          findsOneWidget,
        );

        // The (scrollable) menu itself introduces no overflow at 360dp.
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'reports a missing referenced tag from the compact file export',
      (tester) async {
        final baseRepos = openTestRepositories();
        await baseRepos.dances.create(_dance(id: 'd1'));
        final repos = CompendiumRepositories(
          baseRepos.db,
          contraTaxonomy,
          dances: _DanglingDances(
            baseRepos.db,
            contraTaxonomy,
            _dance(id: 'd1', tagIds: const ['missing-tag']),
          ),
        );
        final library = await buildLibrary(repos);

        await _pumpDetail(
          tester,
          repos,
          'd1',
          surfaceSize: const Size(360, 800),
          dialectLibrary: library,
        );

        await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('overflow-share-dance-bundle')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            "Couldn't share this dance. Your dance is unchanged. Try again.",
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('on Linux the overflow dance file action saves, not shares', (
      tester,
    ) async {
      isBundleShareUnsupported = () => true;
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
      final library = await buildLibrary(repos);
      final saved = <String>[];

      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
        shareInvoker: (_) async => fail('share_plus cannot carry files here'),
        jsonExportDelivery: JsonExportDelivery(
          saveInvoker: (json, fileName) async {
            saved.add(fileName);
            return JsonSaveResult(
              path: '/Documents/$fileName',
              fileName: fileName,
            );
          },
        ),
      );

      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      expect(find.text('Share dance file'), findsNothing);
      expect(find.text('Save dance file…'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('overflow-share-dance-bundle')),
      );
      await tester.pumpAndSettle();

      expect(saved, ['Narrow_Dance.ccshare']);
      expect(
        find.text(
          '"Narrow_Dance.ccshare" saved to /Documents/Narrow_Dance.ccshare.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('overflow Export actions are reachable and Copy works', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
      final library = await buildLibrary(repos);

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

      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
      );

      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();

      // The export actions are flattened directly into the overflow menu.
      expect(find.text('Share dance (text)'), findsOneWidget);
      expect(find.text('Copy dance'), findsOneWidget);
      expect(find.text('Export / print PDF'), findsOneWidget);

      // Copy is wired to the same shared plain-text renderer as DanceExportMenu.
      await tester.tap(find.byKey(const ValueKey('overflow-copy-dance')));
      await tester.pumpAndSettle();
      expect(find.text('Dance copied to clipboard.'), findsOneWidget);
      expect(clipboardText, contains('Narrow Dance'));
    });

    testWidgets(
      'overflow Share text shows the export-error snackbar when the share '
      'throws an Error, not an Exception',
      (tester) async {
        final sink = _RecordingSink();
        installCaughtErrorLog(sink);
        addTearDown(resetCaughtErrorLogForTesting);
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
        final library = await buildLibrary(repos);

        await _pumpDetail(
          tester,
          repos,
          'd1',
          surfaceSize: const Size(360, 800),
          dialectLibrary: library,
          shareInvoker: (params) async => throw StateError('no share target'),
        );
        final l10n = AppLocalizations.of(
          tester.element(find.byType(DanceDetailScreen)),
        );

        await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('overflow-share-dance')));
        await tester.pumpAndSettle();

        expect(find.text(l10n.exportShareDanceError), findsOneWidget);
        expect(sink.sources, ['dance_export_actions.shareText']);
      },
    );

    testWidgets(
      'overflow PDF shows the export-error snackbar when the layouter '
      'throws an Error, not an Exception',
      (tester) async {
        final sink = _RecordingSink();
        installCaughtErrorLog(sink);
        addTearDown(resetCaughtErrorLogForTesting);
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
        final library = await buildLibrary(repos);

        await _pumpDetail(
          tester,
          repos,
          'd1',
          surfaceSize: const Size(360, 800),
          dialectLibrary: library,
          pdfLayouter: ({required name, required onLayout}) async =>
              throw StateError('no printer'),
        );
        final l10n = AppLocalizations.of(
          tester.element(find.byType(DanceDetailScreen)),
        );

        await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('overflow-export-pdf')));
        await tester.pumpAndSettle();

        expect(find.text(l10n.exportDanceError), findsOneWidget);
        expect(sink.sources, ['dance_export_actions.exportPdf']);
      },
    );

    testWidgets('the overflow PDF export lays out the paper the print dialog '
        'chose, not A4 (OUT-4)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
      final library = await buildLibrary(repos);
      LayoutCallback? captured;

      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
        pdfLayouter: ({required name, required onLayout}) async =>
            captured = onLayout,
      );
      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-export-pdf')));
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(pdfMediaBox(await captured!(PdfPageFormat.letter)), (612, 792));
    });

    testWidgets(
      'the compact overflow Copy respects a deselected DanceShareFieldsScope '
      'field (issue #1434 review finding)',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'c1', name: 'Gene Hubert'),
        );
        await repos.dances.create(
          _dance(id: 'd1', title: 'Narrow Dance', authorIds: ['c1']),
        );
        final library = await buildLibrary(repos);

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

        await _pumpDetail(
          tester,
          repos,
          'd1',
          surfaceSize: const Size(360, 800),
          dialectLibrary: library,
          shareFields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.authors),
        );

        await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('overflow-copy-dance')));
        await tester.pumpAndSettle();

        expect(clipboardText, isNotNull);
        expect(clipboardText, contains('Narrow Dance'));
        expect(
          clipboardText,
          isNot(contains('Gene Hubert')),
          reason:
              'the compact overflow path must read the live '
              'DanceShareFieldsScope too — mutating out that pass-through '
              'must turn this red',
        );
      },
    );

    testWidgets('overflow JSON Save writes the canonical payload only', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final dance = _dance(id: 'd1', title: 'Narrow Dance');
      await repos.dances.create(dance);
      final library = await buildLibrary(repos);
      String? savedJson;
      String? savedName;
      var copies = 0;
      var shares = 0;

      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
        jsonExportDelivery: JsonExportDelivery(
          choicePicker: (_) async => JsonExportChoice.save,
          saveInvoker: (json, fileName) async {
            savedJson = json;
            savedName = fileName;
            return JsonSaveResult(
              path: '/Documents/$fileName',
              fileName: fileName,
            );
          },
          clipboardWriter: (_) async => copies++,
          shareInvoker: (_) async => shares++,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-share-dance-json')));
      await tester.pumpAndSettle();

      expect(savedName, 'Narrow_Dance.json');
      final actual = jsonDecode(savedJson!) as Map<String, dynamic>;
      final expected =
          jsonDecode(
                buildDanceShareBundle(
                  dance,
                  choreographerFor: (_) => null,
                  tagFor: (_) => null,
                  publishedSourceFor: (_) => null,
                  customFieldFor: (_) => null,
                ),
              )
              as Map<String, dynamic>;
      actual.remove('exportedAt');
      expected.remove('exportedAt');
      expect(actual, expected);
      expect(copies, 0);
      expect(shares, 0);
      expect(
        find.text('"Narrow_Dance.json" saved to /Documents/Narrow_Dance.json.'),
        findsOneWidget,
      );
    });

    testWidgets('overflow JSON Share preserves the share contract', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
      final library = await buildLibrary(repos);
      ShareParams? shared;
      String? stagedJson;
      String? stagedName;

      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
        jsonExportDelivery: JsonExportDelivery(
          choicePicker: (_) async => JsonExportChoice.share,
          bundleFileWriter: (json, fileName) async {
            stagedJson = json;
            stagedName = fileName;
            return XFile('/tmp/$fileName', mimeType: 'application/json');
          },
          shareInvoker: (params) async => shared = params,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-share-dance-json')));
      await tester.pumpAndSettle();

      expect(stagedJson, isNotNull);
      expect(stagedName, 'Narrow_Dance.json');
      expect(shared, isNotNull);
      expect(shared!.files!.single.mimeType, 'application/json');
      expect(shared!.fileNameOverrides, ['Narrow_Dance.json']);
      expect(shared!.subject, 'Narrow Dance');
      expect(shared!.sharePositionOrigin, isNotNull);
    });

    testWidgets('overflow JSON opens a real choice dialog after popup closes', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
      final library = await buildLibrary(repos);

      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
      );

      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-share-dance-json')));
      await tester.pumpAndSettle();

      expect(find.text('Export JSON'), findsOneWidget);
      expect(find.text('Copy raw JSON'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Export JSON'), findsNothing);
    });

    testWidgets('each overflow export item reaches its seam exactly once', (
      tester,
    ) async {
      // Characterisation test for the DanceExportActions extraction (CS-10b):
      // passes before and after the move, pinning that the compact export items
      // (all but Show code, which opens a screen and is tested below) keep
      // reaching the same seams. The bundle item runs the Linux Save-As
      // branch so it is observable through `saveInvoker` without a temp dir.
      isBundleShareUnsupported = () => true;
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
      final library = await buildLibrary(repos);

      final shares = <ShareParams>[];
      final pdfNames = <String>[];
      final saved = <String>[];
      var jsonCopies = 0;
      final clipboardWrites = <String?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardWrites.add((call.arguments as Map)['text'] as String?);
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

      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
        shareInvoker: (params) async => shares.add(params),
        pdfLayouter: ({required name, required onLayout}) async =>
            pdfNames.add(name),
        jsonExportDelivery: JsonExportDelivery(
          choicePicker: (_) async => JsonExportChoice.copy,
          clipboardWriter: (_) async => jsonCopies++,
          saveInvoker: (json, fileName) async {
            saved.add(fileName);
            return JsonSaveResult(path: '', fileName: fileName);
          },
        ),
      );

      Future<void> tapItem(String key) async {
        await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      await tapItem('overflow-share-dance');
      expect(shares, hasLength(1));
      expect(shares.single.text, contains('Narrow Dance'));
      expect(shares.single.subject, 'Narrow Dance');

      await tapItem('overflow-share-dance-bundle');
      expect(saved, ['Narrow_Dance.ccshare']);
      expect(shares, hasLength(1), reason: 'file shares are Save As here');

      await tapItem('overflow-copy-dance');
      expect(clipboardWrites, hasLength(1));
      expect(clipboardWrites.single, contains('Narrow Dance'));

      await tapItem('overflow-share-dance-json');
      expect(jsonCopies, 1);
      expect(saved, hasLength(1), reason: 'JSON Copy must not save');

      await tapItem('overflow-export-pdf');
      expect(pdfNames, ['Narrow_Dance']);

      expect(shares, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('wide export menu forwards shareInvoker, pdfLayouter, and '
        'jsonExportDelivery', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Wide Dance'));
      ShareParams? shared;
      String? pdfName;
      String? savedJson;
      String? savedName;

      await _pumpDetail(
        tester,
        repos,
        'd1',
        shareInvoker: (params) async => shared = params,
        pdfLayouter: ({required name, required onLayout}) async =>
            pdfName = name,
        jsonExportDelivery: JsonExportDelivery(
          choicePicker: (_) async => JsonExportChoice.save,
          saveInvoker: (json, fileName) async {
            savedJson = json;
            savedName = fileName;
            return JsonSaveResult(
              path: '/Documents/$fileName',
              fileName: fileName,
            );
          },
        ),
      );

      Future<void> tapExport(String label) async {
        await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await tapExport('Share dance (text)');
      expect(shared, isNotNull);
      expect(shared!.text, contains('Wide Dance'));

      await tapExport('Export / print PDF');
      expect(pdfName, 'Wide_Dance');

      await tapExport('Export dance as JSON');
      expect(savedName, 'Wide_Dance.json');
      expect(savedJson, isNotNull);
      expect(savedJson, contains('Wide Dance'));
    });

    testWidgets('the overflow Show code item opens that dance as a code', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
      final library = await buildLibrary(repos);
      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
      );

      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-show-code')));
      await tester.pumpAndSettle();

      expect(find.byType(DanceCodeScreen), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('dance-code-title')))
            .data,
        'Narrow Dance',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('overflow dialect switch still changes the active dialect', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));
      final library = await buildLibrary(repos);

      await _pumpDetail(
        tester,
        repos,
        'd1',
        surfaceSize: const Size(360, 800),
        dialectLibrary: library,
      );

      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();

      // Pick a different dialect directly from the overflow (no nested popup).
      await tester.tap(
        find.byKey(
          ValueKey('dialect-quick-switch-${Dialect.leadsFollows.name}'),
        ),
      );
      await tester.pumpAndSettle();

      expect(library.activeName, Dialect.leadsFollows.name);
    });
  });

  testWidgets('figure table groups by section and toggles dialect', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');

    // Section header A1 is derived (figure starts at beat 0).
    expect(find.text('A1'), findsOneWidget);
    // Default view applies the Larks/Robins preset: role2s -> robins.
    expect(find.text('robins chain'), findsOneWidget);

    // Toggle to canonical: role tokens are shown verbatim.
    await tester.tap(find.byKey(const ValueKey('dialect-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('role2s chain'), findsOneWidget);
  });

  testWidgets('opens in the saved default rendering (ROADMAP G.6b)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(
      kDefaultDanceDetailRenderingKey,
      DanceDetailRendering.canonical.name,
    );
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1', canonicalFigureText: true);

    // No toggle interaction: the detail opens showing canonical tokens
    // instead of the active Larks/Robins dialect.
    expect(find.text('role2s chain'), findsOneWidget);
    expect(find.text('Robins chain'), findsNothing);
    // The in-view toggle reflects the seeded canonical state.
    expect(
      tester.widget<Switch>(find.byKey(const ValueKey('dialect-toggle'))).value,
      isTrue,
    );
  });

  testWidgets('figure row announces the verbose form to assistive tech', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(
            move: 'allemande',
            params: {'hand': 'left', 'travel': 1.5, 'beats': 8},
          ),
        ],
      ),
    );
    final handle = tester.ensureSemantics();

    await _pumpDetail(tester, repos, 'd1', canonicalFigureText: true);

    // Sighted users still see the terse, glyph-bearing display text.
    expect(find.text('neighbor allemande left 1½'), findsOneWidget);

    // Screen readers get the spoken-friendly expansion (no notation glyphs) as
    // the row's single merged semantics label.
    final semantics = tester.getSemantics(
      find.bySemanticsLabel(RegExp('one and a half times')),
    );
    expect(
      semantics.label,
      contains('neighbor allemande left one and a half times, 8 beats'),
    );
    expect(semantics.label, isNot(contains('1½')));
    handle.dispose();
  });

  testWidgets('shows status banner for a broken dance', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', status: DanceStatus.broken));

    await _pumpDetail(tester, repos, 'd1', canonicalFigureText: true);

    expect(find.text('Broken'), findsOneWidget);
  });

  testWidgets('shows a banner for a draft dance', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'draft-dance', status: DanceStatus.draft),
    );

    await _pumpDetail(tester, repos, 'draft-dance');

    expect(find.text('Draft'), findsOneWidget);
  });

  testWidgets('shows a banner for a variation dance', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'variation-dance', status: DanceStatus.variation),
    );

    await _pumpDetail(tester, repos, 'variation-dance');

    expect(find.text('Variation'), findsOneWidget);
  });

  for (final status in [
    DanceStatus.deprecated,
    DanceStatus.broken,
    DanceStatus.draft,
    DanceStatus.variation,
  ]) {
    testWidgets('the ${status.name} banner uses the same glyph as the '
        'Collection list chip', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', status: status));

      await _pumpDetail(tester, repos, 'd1');

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final expected = danceStatusPresentation(status, l10n);
      final banner = find.ancestor(
        of: find.text(expected.label),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: banner.first, matching: find.byIcon(expected.icon)),
        findsOneWidget,
      );
    });
  }

  testWidgets('shows provenance line', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        provenance: Provenance(
          source: ProvenanceSource.callersbox,
          importedAt: _now,
          license: 'CC BY-NC',
        ),
      ),
    );

    await _pumpDetail(tester, repos, 'd1');

    expect(find.textContaining("The Caller's Box"), findsOneWidget);
    expect(find.textContaining('CC BY-NC'), findsOneWidget);
  });

  testWidgets('a NONE licence reads as No license in the provenance line', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        provenance: Provenance(
          source: ProvenanceSource.publishedCollection,
          importedAt: _now,
          license: 'NONE',
        ),
      ),
    );

    await _pumpDetail(tester, repos, 'd1');

    expect(
      find.text('via a published collection · No license'),
      findsOneWidget,
    );
    expect(find.textContaining('NONE'), findsNothing);
  });

  testWidgets('the provenance line uses the case German takes after "via"', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        provenance: Provenance(
          source: ProvenanceSource.publishedCollection,
          importedAt: _now,
        ),
      ),
    );

    await _pumpDetail(tester, repos, 'd1', locale: const Locale('de'));

    expect(find.text('via eine veröffentlichte Sammlung'), findsOneWidget);
  });

  testWidgets('Edit action opens the editor', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Editable'));

    await _pumpDetail(tester, repos, 'd1');

    await tester.tap(find.byKey(const ValueKey('edit-dance')));
    await tester.pumpAndSettle();

    expect(find.text('Edit dance'), findsOneWidget);
    expect(find.byKey(const ValueKey('title-field')), findsOneWidget);
  });

  testWidgets('missing dance shows not-found', (tester) async {
    final repos = openTestRepositories();
    await _pumpDetail(tester, repos, 'nope');
    expect(find.text('Dance not found.'), findsOneWidget);
    // Nowhere to go back to (the wide Collection pane is like this): the
    // message stands alone, with no disabled button implying a retry.
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byKey(const ValueKey('load-error-back')), findsNothing);
  });

  testWidgets('a missing dance with a close callback offers Back', (
    tester,
  ) async {
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: openTestRepositories(),
          child: ActiveDialectScope(
            notifier: ValueNotifier(Dialect.larksRobins),
            child: child!,
          ),
        ),
        home: DanceDetailScreen(danceId: 'nope', onClose: () => closed = true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('load-error-back')));
    expect(closed, isTrue);
  });

  testWidgets('a pushed missing dance offers Back, and Back leaves', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDetail(tester, repos, 'nope', pushed: true);
    expect(find.text('Dance not found.'), findsOneWidget);
    // Gone, so nothing to retry; Back is the way forward.
    expect(find.byKey(const ValueKey('load-error-retry')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('load-error-back')));
    await tester.pumpAndSettle();
    expect(find.text('Dance not found.'), findsNothing);
    expect(find.byKey(const ValueKey('open-detail')), findsOneWidget);
  });

  // ── Duplicate ──────────────────────────────────────────────────────────────

  testWidgets(
    'Duplicate creates an independent copy titled "<title> (copy)" and '
    'navigates to it',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'River Run'));

      await _pumpDetail(tester, repos, 'd1');

      await tapDanceOverflowAction(tester, 'duplicate-dance');

      // We are now on the detail screen for the copy.
      expect(find.text('River Run (copy)'), findsOneWidget);

      // Two dances exist: original and copy.
      final all = await repos.dances.listAll();
      expect(all.length, 2);
      expect(all.map((d) => d.title).toSet(), {
        'River Run',
        'River Run (copy)',
      });

      // The copy has a different id.
      final original = all.firstWhere((d) => d.title == 'River Run');
      final copy = all.firstWhere((d) => d.title == 'River Run (copy)');
      expect(copy.id, isNot(original.id));

      // The copy has no provenance (independent record).
      expect(copy.provenance, isNull);
    },
  );

  testWidgets('Duplicate preserves figures and metadata on the copy', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Petronella Jig',
        figures: [
          Figure(move: 'petronella', params: const {'beats': 8}),
        ],
        hook: 'A great hook',
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await tapDanceOverflowAction(tester, 'duplicate-dance');

    // The copy's detail screen shows the same hook/figures.
    expect(find.text('A great hook'), findsOneWidget);
    expect(find.text('Petronella Jig (copy)'), findsOneWidget);

    final copy = (await repos.dances.listAll()).firstWhere(
      (d) => d.title == 'Petronella Jig (copy)',
    );
    expect(figuresOf(copy).length, 1);
    expect(figuresOf(copy).first.move, 'petronella');
    expect(copy.hook, 'A great hook');
  });

  testWidgets('overview is presented in a card and figure rows are separated', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Separated Reel',
        figures: [
          Figure(move: 'balance', params: const {'beats': 8}),
          Figure(move: 'swing', params: const {'beats': 8}),
          Figure(move: 'circle', params: const {'beats': 8}),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');

    // Overview title sits in a Card, styled as the Fraunces headline.
    final title = tester.widget<Text>(find.text('Separated Reel'));
    final expected = Theme.of(
      tester.element(find.text('Separated Reel')),
    ).textTheme.headlineMedium;
    expect(title.style, expected);
    expect(
      find.ancestor(
        of: find.text('Separated Reel'),
        matching: find.byType(Card),
      ),
      findsOneWidget,
    );

    // Consecutive figure rows are divided by outlineVariant separators.
    expect(find.byType(Divider), findsWidgets);
  });

  testWidgets('Duplicate succeeds for a dance that has links', (tester) async {
    // Regression: duplicating a dance with links used to reuse the link ids
    // and crash on the DanceLinks primary-key constraint.
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Linked Dance',
        links: [
          DanceLink(id: 'l1', kind: LinkKind.video, url: 'https://v'),
          DanceLink(id: 'l2', kind: LinkKind.source, url: 'https://s'),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await tapDanceOverflowAction(tester, 'duplicate-dance');

    expect(find.text('Linked Dance (copy)'), findsOneWidget);
    final copy = (await repos.dances.listAll()).firstWhere(
      (d) => d.title == 'Linked Dance (copy)',
    );
    expect(copy.links.length, 2);
    expect(copy.links.map((l) => l.id).toSet(), isNot(contains('l1')));
  });

  // ── Soft-delete ────────────────────────────────────────────────────────────

  testWidgets('Delete soft-deletes the dance, pops back to the list, and shows '
      'an undo snackbar', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Doomed Dance'));

    await tester.binding.setSurfaceSize(const Size(1200, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(notifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: notifier, child: child!),
        ),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: GestureDetector(
              onTap: () => Navigator.of(ctx).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DanceDetailScreen(danceId: 'd1'),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Doomed Dance'), findsOneWidget);
    await tapDanceOverflowAction(tester, 'delete-dance');

    // Popped back to the previous screen.
    expect(find.text('open'), findsOneWidget);
    expect(find.text('Doomed Dance'), findsNothing);

    // Snackbar with undo action appears.
    expect(find.text('"Doomed Dance" deleted.'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    // Dance is soft-deleted (not hard-deleted).
    final deleted = await repos.dances.getById('d1', includeDeleted: true);
    expect(deleted, isNotNull);
    expect(deleted!.deletedAt, isNotNull);

    // Dance no longer appears in normal listAll.
    final visible = await repos.dances.listAll();
    expect(visible.where((d) => d.id == 'd1'), isEmpty);
  });

  testWidgets('Undo on the delete snackbar restores the dance', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Undo Me'));

    await tester.binding.setSurfaceSize(const Size(1200, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(notifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: notifier, child: child!),
        ),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: GestureDetector(
              onTap: () => Navigator.of(ctx).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DanceDetailScreen(danceId: 'd1'),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tapDanceOverflowAction(tester, 'delete-dance');

    // Tap Undo.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    // Dance is no longer soft-deleted.
    final dance = await repos.dances.getById('d1');
    expect(dance, isNotNull);
    expect(dance!.deletedAt, isNull);
  });

  testWidgets(
    'a second tap on delete while the first write is in flight is ignored',
    (tester) async {
      // Re-entrancy guard on `_delete`. Without it, both taps run: the dance is
      // soft-deleted twice and the route is popped twice — and because the
      // second pop lands while the first is already in `popping`, it targets
      // the route *underneath*. On a phone the detail screen sits directly on
      // the shell root, so the surplus pop empties the navigator (blank app,
      // no exception). Hold `softDelete` open on a gate so the window is
      // deterministic rather than a race against SQLite.
      final db = openWidgetTestDatabase();
      final dances = _GatedDanceRepository(db, contraTaxonomy);
      final repos = CompendiumRepositories(db, contraTaxonomy, dances: dances);
      await repos.dances.create(_dance(id: 'd1', title: 'Doomed Dance'));

      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: notifier, child: child!),
          ),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: GestureDetector(
                onTap: () => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DanceDetailScreen(danceId: 'd1'),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final overflow = find.byKey(const ValueKey('dance-actions-overflow'));
      final delete = find.byKey(const ValueKey('delete-dance'));
      await tester.tap(overflow);
      await tester.pumpAndSettle();
      await tester.tap(delete);
      await tester.pump();
      expect(dances.softDeleteCalls, 1);
      // Second tap lands while the first soft-delete is still awaiting.
      await tester.pumpAndSettle();
      await tester.tap(overflow);
      await tester.pumpAndSettle();
      await tester.tap(delete, warnIfMissed: false);
      await tester.pump();
      // The in-flight delete disables the entry, so the menu is still open;
      // close it so the pop that follows the delete lands on the detail route.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      dances.release();
      await tester.pumpAndSettle();

      expect(dances.softDeleteCalls, 1);
      // Exactly one pop: the home route is still there, the detail is gone.
      expect(find.text('open'), findsOneWidget);
      expect(find.byType(DanceDetailScreen), findsNothing);
      expect(find.byKey(const ValueKey('deleted-snackbar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  // ── Active dialect threading ───────────────────────────────────────────────

  testWidgets('figure table uses active dialect and toggle shows canonical', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
      ),
    );

    await _pumpDetail(
      tester,
      repos,
      'd1',
      activeDialect: Dialect.larksRobins,
      canonicalFigureText: true,
    );

    // Active dialect = Larks/Robins: role2s → robins.
    expect(find.text('robins chain'), findsOneWidget);
    // Toggle is visible because active dialect is not canonical.
    expect(find.byKey(const ValueKey('dialect-toggle')), findsOneWidget);

    // Toggle to canonical.
    await tester.tap(find.byKey(const ValueKey('dialect-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('role2s chain'), findsOneWidget);
  });

  testWidgets('with Gents/Ladies dialect figure table shows those terms', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
      ),
    );

    await _pumpDetail(
      tester,
      repos,
      'd1',
      activeDialect: Dialect(
        name: 'Gents/Ladies',
        roles: const {'role1': RoleTerm('Gent'), 'role2': RoleTerm('Lady')},
      ),
      canonicalFigureText: true,
    );

    // role2s → Ladies in Gents/Ladies dialect.
    expect(find.text('Ladies chain'), findsOneWidget);
    // Toggle is present (non-canonical dialect).
    expect(find.byKey(const ValueKey('dialect-toggle')), findsOneWidget);
  });

  testWidgets('with Canonical dialect the dialect toggle is hidden', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
      ),
    );

    await _pumpDetail(
      tester,
      repos,
      'd1',
      activeDialect: Dialect.canonical,
      canonicalFigureText: true,
    );

    // Toggle is hidden when active dialect is already canonical.
    expect(find.byKey(const ValueKey('dialect-toggle')), findsNothing);
    // Canonical role tokens shown.
    expect(find.text('role2s chain'), findsOneWidget);
  });

  // A borrowed English figure in a contra dance shown in Canonical: the switch
  // shows only when the English dialect words that figure (#2996).
  for (final (what, added, shows) in [
    ('an untouched', '', findsNothing),
    ('an edited', ' indeed', findsOneWidget),
  ]) {
    testWidgets('the dialect toggle under $what wording of a borrowed figure', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          figures: [
            Figure(
              move: 'ecd_honor',
              params: const {
                'who': ['partners'],
                'beats': 4,
              },
            ),
          ],
        ),
      );
      final starting = FigureRenderer(
        shippedTaxonomies.forForm(DanceForm.ecd),
      ).moveWordingTemplate('ecd_honor')!;
      await _pumpDetail(
        tester,
        repos,
        'd1',
        dialects: DialectsByForm({
          DanceForm.contra: Dialect.canonical,
          DanceForm.ecd: Dialect.canonical.copyWith(
            moveWordings: {'ecd_honor': '$starting$added'},
          ),
        }),
      );
      expect(find.byKey(const ValueKey('dialect-toggle')), shows);
    });
  }

  // One the English dialect words only for saying how another figure is danced
  // (#2996) differs only where it reads that way.
  for (final (where, build, shows)
      in <(String, Figure Function(Figure), Matcher)>[
        ('a line of its own', (f) => f, findsNothing),
        (
          'a modifier\'s core',
          (f) => Figure.modifier(
            figures: [
              f,
              Figure(move: 'swing'),
            ],
            beats: 8,
          ),
          findsNothing,
        ),
        (
          'a modifier\'s child',
          (f) => Figure.modifier(
            figures: [
              Figure(move: 'swing'),
              f,
            ],
            beats: 8,
          ),
          findsOneWidget,
        ),
        (
          'the second side of a meanwhile child',
          (f) => Figure.modifier(
            figures: [
              Figure(move: 'swing'),
              Figure.meanwhile(
                figures: [
                  Figure(move: 'swing'),
                  f,
                ],
                beats: 8,
              ),
            ],
            beats: 8,
          ),
          findsNothing,
        ),
      ]) {
    testWidgets('the dialect toggle when a borrowed figure worded as a '
        'modifier is $where', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          figures: [
            build(
              Figure(
                move: 'ecd_honor',
                params: const {
                  'who': ['partners'],
                  'beats': 4,
                },
              ),
            ),
          ],
        ),
      );
      await _pumpDetail(
        tester,
        repos,
        'd1',
        dialects: DialectsByForm({
          DanceForm.contra: Dialect.canonical,
          DanceForm.ecd: Dialect.canonical.copyWith(
            moveWordings: {gerundWordingKey('ecd_honor'): 'bowing'},
          ),
        }),
      );
      expect(find.byKey(const ValueKey('dialect-toggle')), shows);
    });
  }

  // The Canonical switch changes what the page shows. The text a caller copies
  // or shares from the page stays in their active dialect, as the sharing guide
  // says ("Which words a dance export uses"). The wide export menu and the
  // overflow menu build their export dialect at separate sites, so each gets
  // its own cases.
  group('the Canonical switch changes the page, not the exports', () {
    for (final narrow in [false, true]) {
      final surface = narrow ? 'overflow menu' : 'export menu';

      Future<void> pumpWithSwitchOn(
        WidgetTester tester, {
        required void Function(String text) onCopy,
        required void Function(String text) onShare,
      }) async {
        // The narrow overflow reaches the real `SharePlus`; the wide export
        // menu uses the screen's `shareInvoker` seam.
        const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              onCopy((call.arguments as Map)['text'] as String);
            }
            return null;
          },
        );
        if (narrow) {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            shareChannel,
            (call) async {
              if (call.method != 'share') return null;
              onShare((call.arguments as Map)['text'] as String);
              return 'dev.fluttercommunity.plus/share/dismissed';
            },
          );
        }
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
          if (narrow) {
            tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
              shareChannel,
              null,
            );
          }
        });
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(
            id: 'd1',
            figures: [
              Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
            ],
          ),
        );
        await _pumpDetail(
          tester,
          repos,
          'd1',
          activeDialect: Dialect.larksRobins,
          canonicalFigureText: true,
          surfaceSize: narrow ? const Size(360, 800) : const Size(1200, 2400),
          shareInvoker: narrow
              ? null
              : (params) async => onShare(params.text ?? ''),
        );
        // Prove the switch is on and the page changed, so a green run below
        // cannot be a switch that never flipped.
        expect(find.text('robins chain'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('dialect-toggle')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Switch>(find.byKey(const ValueKey('dialect-toggle')))
              .value,
          isTrue,
        );
        expect(find.text('role2s chain'), findsOneWidget);
        expect(find.text('robins chain'), findsNothing);
      }

      testWidgets('Copy dance keeps the active dialect with the switch on '
          '($surface)', (tester) async {
        final copies = <String>[];
        await pumpWithSwitchOn(
          tester,
          onCopy: copies.add,
          onShare: (_) => fail('Copy dance must not share'),
        );

        if (narrow) {
          await tester.tap(
            find.byKey(const ValueKey('dance-actions-overflow')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('overflow-copy-dance')));
        } else {
          await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Copy dance'));
        }
        await tester.pumpAndSettle();

        expect(copies, hasLength(1));
        expect(copies.single, contains('robins chain'));
        expect(copies.single, isNot(contains('role2s')));
      });

      testWidgets('Share dance (text) keeps the active dialect with the switch '
          'on ($surface)', (tester) async {
        final shares = <String>[];
        await pumpWithSwitchOn(
          tester,
          onCopy: (_) => fail('Share dance (text) must not copy'),
          onShare: shares.add,
        );

        if (narrow) {
          await tester.tap(
            find.byKey(const ValueKey('dance-actions-overflow')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('overflow-share-dance')));
        } else {
          await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Share dance (text)'));
        }
        await tester.pumpAndSettle();

        expect(shares, hasLength(1));
        expect(shares.single, contains('robins chain'));
        expect(shares.single, isNot(contains('role2s')));
      });
    }
  });

  testWidgets('canonical figure text gate off opens in the active dialect', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1', canonicalFigureText: false);

    expect(find.text('robins chain'), findsOneWidget);
    expect(find.text('role2s chain'), findsNothing);
    expect(find.byKey(const ValueKey('dialect-toggle')), findsNothing);
  });

  testWidgets('opening a detail migrates the legacy canonical default', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(
      kDefaultDanceDetailRenderingKey,
      DanceDetailRendering.canonical.name,
    );
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1', canonicalFigureText: null);

    expect(await repos.settings.get(kCanonicalFigureTextKey), isFalse);
    expect(
      await repos.settings.get(kDefaultDanceDetailRenderingKey),
      DanceDetailRendering.activeDialect.name,
    );
    expect(find.text('robins chain'), findsOneWidget);
    expect(find.text('role2s chain'), findsNothing);
  });

  testWidgets('changing the gate does not update an already-open detail', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
      ),
    );
    await repos.settings.set(kDefaultDanceDetailRenderingKey, 'canonical');

    await _pumpDetail(tester, repos, 'd1', canonicalFigureText: true);
    expect(find.text('role2s chain'), findsOneWidget);
    expect(find.byKey(const ValueKey('dialect-toggle')), findsOneWidget);

    await repos.settings.set(kCanonicalFigureTextKey, false);
    await tester.pumpAndSettle();

    expect(find.text('role2s chain'), findsOneWidget);
    expect(find.byKey(const ValueKey('dialect-toggle')), findsOneWidget);
  });

  // ── relatedDance links ─────────────────────────────────────────────────────

  testWidgets('relatedDance link shows target dance title, not raw id', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'target', title: 'Petronella Jig'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.relatedDance,
            targetDanceId: 'target',
            label: '',
          ),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await expandDanceLinks(tester);

    // Title is shown, not the raw id.
    expect(find.text('Petronella Jig'), findsOneWidget);
    expect(find.text('target'), findsNothing);
  });

  testWidgets('relatedDance link with a note shows "Title — note", read '
      'together as one button (#3120 P10)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'target', title: 'Hidden Title'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.relatedDance,
            targetDanceId: 'target',
            label: 'See this one',
          ),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await expandDanceLinks(tester);

    // The note follows the title; it no longer stands in for it.
    expect(find.text('Hidden Title — See this one'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.byKey(const ValueKey('link-row-l1'))),
      matchesSemantics(
        label: 'Hidden Title — See this one',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('relatedDance link to a soft-deleted target is hidden', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // Create the target dance and then soft-delete it to simulate a link
    // whose target has been removed from the visible collection.
    await repos.dances.create(_dance(id: 'gone-target', title: 'Was Here'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.relatedDance,
            targetDanceId: 'gone-target',
            label: '',
            transitive: true,
          ),
        ],
      ),
    );
    await repos.dances.softDelete('gone-target', at: DateTime.now().toUtc());

    await _pumpDetail(tester, repos, 'd1');

    // Soft deletion preserves the link for restoration, but it is not shown
    // while the target is tombstoned.
    expect(find.byKey(const ValueKey('link-row-l1')), findsNothing);
    expect(find.text('(missing dance)'), findsNothing);
    expect(find.byKey(const ValueKey('dance-links-section')), findsNothing);

    await repos.dances.restore(
      'gone-target',
      at: DateTime.now().toUtc().add(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();
    await expandDanceLinks(tester);

    expect(find.byKey(const ValueKey('link-row-l1')), findsOneWidget);
    expect(find.text('Was Here'), findsOneWidget);
  });

  testWidgets('relatedDance link to an absent target remains a missing link', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1'));
    // Preserve a legacy/corrupt dangling row so the display projection's
    // missing-vs-tombstoned distinction is exercised directly.
    await repos.db.customStatement('PRAGMA foreign_keys = OFF');
    await repos.db.customStatement(
      "INSERT INTO dance_links "
      "(id, dance_id, kind, target_dance_id, transitive) "
      "VALUES ('l1', 'd1', 'relatedDance', 'absent-target', 0)",
    );
    await repos.db.customStatement('PRAGMA foreign_keys = ON');

    await _pumpDetail(tester, repos, 'd1');
    await expandDanceLinks(tester);

    expect(find.byKey(const ValueKey('link-row-l1')), findsOneWidget);
    expect(find.text('(missing dance)'), findsOneWidget);
  });

  testWidgets('relatedDance link is tappable when target exists', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'target', title: 'Target Dance', hook: 'target hook'),
    );
    await repos.dances.create(
      _dance(
        id: 'd1',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.relatedDance,
            targetDanceId: 'target',
          ),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await expandDanceLinks(tester);

    // Tap the related-dance link row.
    await tester.tap(find.byKey(const ValueKey('link-row-l1')));
    await tester.pumpAndSettle();

    // Navigated to the target dance's detail screen.
    expect(find.text('Target Dance'), findsOneWidget);
    expect(find.text('target hook'), findsOneWidget);
  });

  testWidgets('renders a cited source: title, author/year, page/number', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.publishedSources.upsert(
      PublishedSource(
        id: 's1',
        title: 'Zesty Contras',
        author: 'Larry Jennings',
        year: 1983,
        url: 'https://example.com/zesty',
      ),
    );
    await repos.dances.create(
      _dance(id: 'd1', title: 'Cited Dance').copyWith(
        sourceCitations: [
          SourceCitation(sourceId: 's1', page: '12-14', number: 'A1'),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');

    expect(find.text('Published sources'), findsOneWidget);
    expect(find.byKey(const ValueKey('source-citation-s1')), findsOneWidget);
    expect(find.text('Zesty Contras — Larry Jennings, 1983'), findsOneWidget);
    expect(find.text('p. 12-14, no. A1'), findsOneWidget);
    expect(find.text('https://example.com/zesty'), findsOneWidget);
  });

  group('add to program', () {
    Program program({
      required String id,
      String title = 'Friday Night',
      DateTime? eventDate,
      List<ProgramSlot> slots = const [],
      DateTime? updatedAt,
    }) => Program(
      id: id,
      title: title,
      eventDate: eventDate,
      slots: slots,
      createdAt: _now,
      updatedAt: updatedAt ?? _now,
    );

    testWidgets('action is present and a11y-reachable', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Broken Sixpence'));
      final handle = tester.ensureSemantics();

      await _pumpDetail(tester, repos, 'd1');

      final action = find.byKey(const ValueKey('add-dance-to-program'));
      expect(action, findsOneWidget);
      expect(
        tester.getSemantics(action),
        isSemantics(
          tooltip: 'Add to program',
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
        ),
        reason: 'add-to-program action must be labelled, focusable, tappable',
      );
      handle.dispose();
    });

    testWidgets('tapping opens a picker listing existing programs', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Barn Dance',
          eventDate: DateTime.utc(2026, 3, 14),
          slots: [ProgramSlot(id: 's0', position: 0, text: 'Welcome')],
        ),
      );
      await repos.programs.create(program(id: 'p2', title: 'Contra Jam'));

      await _pumpDetail(tester, repos, 'd1');
      await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('program-pick-p1')), findsOneWidget);
      expect(find.byKey(const ValueKey('program-pick-p2')), findsOneWidget);
      expect(find.text('Barn Dance'), findsOneWidget);
      expect(find.text('Contra Jam'), findsOneWidget);
      // Subtitle: status, event date (when set) + slot count, joined with ' · '.
      // The one slot is a numbered note with no dance linked, so the count
      // names it as a note (#3121 P4).
      expect(find.textContaining('· 0 dances · 1 note'), findsOneWidget);
      // A program without an event date shows only status and slot count — no
      // literal "null" leaks in from the omitted date label.
      expect(find.text('Draft · 0 dances'), findsOneWidget);
      expect(find.textContaining('null'), findsNothing);
    });

    testWidgets('a program row is a11y-reachable', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1'));
      await repos.programs.create(program(id: 'p1', title: 'Barn Dance'));
      final handle = tester.ensureSemantics();

      await _pumpDetail(tester, repos, 'd1');
      await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.byKey(const ValueKey('program-pick-p1'))),
        isSemantics(isButton: true, isFocusable: true, hasTapAction: true),
        reason: 'each program row must be a labelled, focusable button',
      );
      handle.dispose();
    });

    testWidgets('selecting a program appends this dance and confirms', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Zesty'));
      await repos.dances.create(_dance(id: 'other', title: 'Other Dance'));
      await repos.programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'other')],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');
      await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-pick-p1')));
      await tester.pumpAndSettle();

      final updated = await repos.programs.getById('p1');
      expect(updated!.slots, hasLength(2));
      expect(updated.slots.last.danceId, 'd1');
      expect(updated.slots.last.position, 1);
      expect(
        find.byKey(const ValueKey('added-to-program-snackbar')),
        findsOneWidget,
      );
      expect(find.text('Added "Zesty" to Friday Night.'), findsOneWidget);
    });

    testWidgets('undo removes the appended slot', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Zesty'));
      await repos.dances.create(_dance(id: 'other', title: 'Other Dance'));
      await repos.programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'other')],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');
      await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-pick-p1')));
      await tester.pumpAndSettle();

      expect((await repos.programs.getById('p1'))!.slots, hasLength(2));

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      final restored = await repos.programs.getById('p1');
      expect(restored!.slots, hasLength(1));
      expect(restored.slots.single.danceId, 'other');
    });

    testWidgets('undo keeps an edit made to the program after the add '
        '(GIG-19)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Zesty'));
      await repos.dances.create(_dance(id: 'other', title: 'Other Dance'));
      await repos.programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'other')],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');
      await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-pick-p1')));
      await tester.pumpAndSettle();

      // While the prompt is up, the program is edited elsewhere: the added
      // dance moved first, a break added, and a guest caller set.
      final added = (await repos.programs.getById('p1'))!;
      final addedSlot = added.slots.last;
      await repos.programs.update(
        added.copyWith(
          slots: [
            addedSlot.copyWith(position: 0),
            added.slots.first.copyWith(position: 1, guestCaller: 'Sam'),
            ProgramSlot(id: 's9', position: 2, text: 'Break'),
          ],
          updatedAt: added.updatedAt.add(const Duration(minutes: 1)),
        ),
      );

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      final restored = (await repos.programs.getById('p1'))!;
      expect(restored.slots.map((s) => s.id), ['s0', 's9']);
      expect(restored.slots.map((s) => s.position), [0, 1]);
      expect(restored.slots.first.guestCaller, 'Sam');
    });

    testWidgets('a write landing while the add Undo is in flight is not '
        'overwritten (GIG-19)', (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      final repos = delayed.repos;
      await repos.dances.create(_dance(id: 'd1', title: 'Zesty'));
      await repos.dances.create(_dance(id: 'other', title: 'Other Dance'));
      await repos.programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'other')],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');
      await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-pick-p1')));
      await tester.pumpAndSettle();
      final added = (await repos.programs.getById('p1'))!;

      // Hold the Undo's write, land another edit, then let the Undo finish.
      delayed.programs.holdNextWrite();
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await delayed.programs.writeStarted;
      await repos.programs.update(
        added.copyWith(
          slots: [
            ...added.slots,
            ProgramSlot(id: 's9', position: 2, text: 'Break'),
          ],
          updatedAt: added.updatedAt.add(const Duration(minutes: 1)),
        ),
      );
      delayed.programs.releaseWrite();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final restored = (await repos.programs.getById('p1'))!;
      expect(restored.slots.map((s) => s.id), ['s0', 's9']);
    });

    group('already-in-this-program marker and ask-first prompt', () {
      Future<CompendiumRepositories> seed(
        WidgetTester tester, {
        required List<ProgramSlot> p1Slots,
      }) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Zesty'));
        await repos.dances.create(_dance(id: 'other', title: 'Other Dance'));
        await repos.programs.create(
          program(id: 'p1', title: 'Barn Dance', slots: p1Slots),
        );
        await repos.programs.create(program(id: 'p2', title: 'Contra Jam'));
        await _pumpDetail(tester, repos, 'd1');
        await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
        await tester.pumpAndSettle();
        return repos;
      }

      final primary = [ProgramSlot(id: 's0', position: 0, danceId: 'd1')];
      final alternateOnly = [
        ProgramSlot(id: 's0', position: 0, danceId: 'other'),
        ProgramSlot(id: 's1', position: 1, danceId: 'd1', isAlt: true),
      ];

      testWidgets('a held dance is marked, an unheld one is not', (
        tester,
      ) async {
        await seed(tester, p1Slots: primary);

        expect(
          find.descendant(
            of: find.byKey(const ValueKey('program-pick-p1')),
            matching: find.textContaining('In this program'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('program-pick-p2')),
            matching: find.textContaining('In this program'),
          ),
          findsNothing,
        );
      });

      testWidgets('an alternate-only match is marked, with its count', (
        tester,
      ) async {
        await seed(
          tester,
          p1Slots: [
            ...alternateOnly,
            ProgramSlot(id: 's2', position: 2, danceId: 'd1', isAlt: true),
          ],
        );

        expect(find.textContaining('In this program ×2'), findsOneWidget);
      });

      testWidgets('tapping a marked program asks; Add again adds one slot', (
        tester,
      ) async {
        final repos = await seed(tester, p1Slots: primary);

        await tester.tap(find.byKey(const ValueKey('program-pick-p1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('add-again-dialog')), findsOneWidget);
        expect(
          find.text('"Zesty" is already in "Barn Dance". Add it again?'),
          findsOneWidget,
        );
        expect((await repos.programs.getById('p1'))!.slots, hasLength(1));

        await tester.tap(find.byKey(const ValueKey('add-again-confirm')));
        await tester.pumpAndSettle();

        final updated = await repos.programs.getById('p1');
        expect(updated!.slots, hasLength(2));
        expect(updated.slots.last.danceId, 'd1');
        expect(
          find.byKey(const ValueKey('added-to-program-snackbar')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('program-pick-p1')), findsNothing);
      });

      testWidgets('Cancel adds nothing and leaves the sheet open', (
        tester,
      ) async {
        final repos = await seed(tester, p1Slots: primary);

        await tester.tap(find.byKey(const ValueKey('program-pick-p1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('add-again-cancel')));
        await tester.pumpAndSettle();

        expect((await repos.programs.getById('p1'))!.slots, hasLength(1));
        expect(find.byKey(const ValueKey('add-again-dialog')), findsNothing);
        expect(find.byKey(const ValueKey('program-pick-p1')), findsOneWidget);
        expect(find.byKey(const ValueKey('program-pick-p2')), findsOneWidget);
      });

      testWidgets('an alternate-only match asks too', (tester) async {
        final repos = await seed(tester, p1Slots: alternateOnly);

        await tester.tap(find.byKey(const ValueKey('program-pick-p1')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('add-again-dialog')), findsOneWidget);
        expect((await repos.programs.getById('p1'))!.slots, hasLength(2));
      });

      testWidgets('an unmarked program adds at once, with no dialog', (
        tester,
      ) async {
        final repos = await seed(tester, p1Slots: primary);

        await tester.tap(find.byKey(const ValueKey('program-pick-p2')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('add-again-dialog')), findsNothing);
        expect((await repos.programs.getById('p2'))!.slots, hasLength(1));
        expect(
          find.byKey(const ValueKey('added-to-program-snackbar')),
          findsOneWidget,
        );
      });
    });

    for (final n in [0, 1, 100]) {
      testWidgets('the New program row is pinned with $n programs', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Zesty'));
        for (var i = 0; i < n; i++) {
          await repos.programs.create(program(id: 'p$i', title: 'Prog $i'));
        }
        await _pumpDetail(tester, repos, 'd1');
        await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
        await tester.pumpAndSettle();

        final create = find.byKey(const ValueKey('add-to-program-create'));
        expect(create, findsOneWidget);
        // Pinned: outside the scrolling list, so it is not a list item.
        expect(
          find.descendant(of: find.byType(ListView), matching: create),
          findsNothing,
        );

        await tester.tap(create);
        await tester.pumpAndSettle();
        expect(await repos.programs.listAll(), hasLength(n + 1));
        expect(
          find.byKey(const ValueKey('created-program-snackbar')),
          findsOneWidget,
        );
      });
    }

    testWidgets('empty program list shows teaching state and can create', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Zesty'));

      await _pumpDetail(tester, repos, 'd1');
      await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('add-to-program-empty')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('add-to-program-create')));
      await tester.pumpAndSettle();

      final programs = await repos.programs.listAll();
      expect(programs, hasLength(1));
      expect(programs.single.slots.single.danceId, 'd1');
      expect(
        find.byKey(const ValueKey('created-program-snackbar')),
        findsOneWidget,
      );
    });

    testWidgets('Create a new program with this dance keeps its one slot and '
        'takes nothing from the Default template (#2337)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Zesty'));
      await seedDefaultProgramTemplate(repos);

      await _pumpDetail(tester, repos, 'd1');
      await tester.tap(find.byKey(const ValueKey('add-dance-to-program')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-to-program-create')));
      await tester.pumpAndSettle();

      final program = (await repos.programs.listAll()).single;
      expect(program.slots.single.danceId, 'd1');
      expect(hasSeededTemplateSlot(program), isFalse);
    });
  });

  // ── External-link launching ──────────────────────────────────────────────

  testWidgets(
    'the Links section starts collapsed, counts its links, and opens on tap',
    (tester) async {
      installFakeUrlLauncher();
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'gone-target', title: 'Gone'));
      await repos.dances.create(
        _dance(
          id: 'd1',
          links: [
            DanceLink(
              id: 'l1',
              kind: LinkKind.video,
              url: 'https://v.example',
              label: 'A video',
            ),
            DanceLink(
              id: 'l2',
              kind: LinkKind.source,
              url: 'https://s.example',
              label: 'A source',
            ),
            // Hidden while its target is soft-deleted, so not counted.
            DanceLink(
              id: 'l3',
              kind: LinkKind.relatedDance,
              targetDanceId: 'gone-target',
            ),
          ],
        ),
      );
      await repos.dances.softDelete('gone-target', at: DateTime.now().toUtc());

      await _pumpDetail(tester, repos, 'd1');

      // The heading shows how many links are folded away; the rows do not
      // show until it is opened.
      expect(find.byKey(const ValueKey('dance-links-section')), findsOneWidget);
      expect(find.text('Links (2)'), findsOneWidget);
      expect(find.byKey(const ValueKey('link-row-l1')), findsNothing);
      expect(find.text('A video'), findsNothing);

      await expandDanceLinks(tester);

      // Open, the rows are there to count, so the heading drops the number.
      expect(find.text('Links'), findsOneWidget);
      expect(find.text('Links (2)'), findsNothing);
      expect(find.byKey(const ValueKey('link-row-l1')), findsOneWidget);
      expect(find.byKey(const ValueKey('link-row-l2')), findsOneWidget);
      expect(find.byKey(const ValueKey('link-row-l3')), findsNothing);
      expect(find.text('A video'), findsOneWidget);

      // Closing it brings the number back.
      await tester.tap(find.text('Links'));
      await tester.pumpAndSettle();
      expect(find.text('Links (2)'), findsOneWidget);
    },
  );

  testWidgets('the folded Links count follows a reload of the dance', (
    tester,
  ) async {
    installFakeUrlLauncher();
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'gone-target', title: 'Gone'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        links: [
          DanceLink(id: 'l1', kind: LinkKind.video, url: 'https://v.example'),
          DanceLink(
            id: 'l2',
            kind: LinkKind.relatedDance,
            targetDanceId: 'gone-target',
          ),
        ],
      ),
    );
    await repos.dances.softDelete('gone-target', at: DateTime.now().toUtc());

    await _pumpDetail(tester, repos, 'd1');
    expect(find.text('Links (1)'), findsOneWidget);

    // Restoring the target brings its link back while the section is still
    // mounted and folded.
    await repos.dances.restore(
      'gone-target',
      at: DateTime.now().toUtc().add(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Links (2)'), findsOneWidget);
    expect(find.text('Links (1)'), findsNothing);
  });

  testWidgets('an opened Links section stays open after scrolling away', (
    tester,
  ) async {
    installFakeUrlLauncher();
    final repos = openTestRepositories();
    // Enough cited sources below the links to scroll the Links section well
    // past the list's cache extent, so it is dropped and rebuilt.
    for (var i = 0; i < 60; i++) {
      await repos.publishedSources.upsert(
        PublishedSource(id: 's$i', title: 'Source $i'),
      );
    }
    await repos.dances.create(
      _dance(
        id: 'd1',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.video,
            url: 'https://v.example',
            label: 'A video',
          ),
        ],
      ).copyWith(
        sourceCitations: [
          for (var i = 0; i < 60; i++) SourceCitation(sourceId: 's$i'),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1', surfaceSize: const Size(400, 800));
    await expandDanceLinks(tester);
    expect(find.byKey(const ValueKey('link-row-l1')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('source-citation-s59')),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    // Fixture check: the section really left the tree.
    expect(find.byKey(const ValueKey('dance-links-section')), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('dance-links-section')),
      -500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('link-row-l1')), findsOneWidget);
    // The rebuilt heading reads the restored state, not the folded default.
    expect(find.text('Links'), findsOneWidget);
  });

  testWidgets('tapping a video link launches its URL externally', (
    tester,
  ) async {
    final fake = installFakeUrlLauncher();
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Linked Dance',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.video,
            url: 'https://youtu.be/abc',
            label: 'Watch it',
          ),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await expandDanceLinks(tester);
    await tester.tap(find.byKey(const ValueKey('link-row-l1')));
    await tester.pumpAndSettle();

    expect(fake.lastLaunchedUrl, 'https://youtu.be/abc');
    expect(fake.launchedModes.single, PreferredLaunchMode.externalApplication);
  });

  testWidgets('tapping a source-citation URL launches it externally', (
    tester,
  ) async {
    final fake = installFakeUrlLauncher();
    final repos = openTestRepositories();
    await repos.publishedSources.upsert(
      PublishedSource(
        id: 's1',
        title: 'Zesty Contras',
        url: 'https://example.com/zesty',
      ),
    );
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Cited Dance',
      ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
    );

    await _pumpDetail(tester, repos, 'd1');
    await tester.tap(find.byKey(const ValueKey('source-citation-s1')));
    await tester.pumpAndSettle();

    expect(fake.lastLaunchedUrl, 'https://example.com/zesty');
    expect(fake.launchedModes.single, PreferredLaunchMode.externalApplication);
  });

  testWidgets('a non-http(s) link URL renders plain text, no launch on tap', (
    tester,
  ) async {
    final fake = installFakeUrlLauncher();
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Linked Dance',
        links: [
          DanceLink(id: 'l1', kind: LinkKind.other, url: 'mailto:a@b.com'),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await expandDanceLinks(tester);

    // Plain-text row: not exposed as a button, and tapping launches nothing.
    final semantics = tester.getSemantics(
      find.byKey(const ValueKey('link-row-l1')),
    );
    expect(semantics, isNot(isSemantics(isButton: true)));

    await tester.tap(find.byKey(const ValueKey('link-row-l1')));
    await tester.pumpAndSettle();
    expect(fake.launchedUrls, isEmpty);
  });

  testWidgets('a launch failure surfaces a SnackBar and does not crash', (
    tester,
  ) async {
    final fake = installFakeUrlLauncher();
    fake.launchResult = false;
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Linked Dance',
        links: [
          DanceLink(id: 'l1', kind: LinkKind.video, url: 'https://v.example'),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await expandDanceLinks(tester);
    await tester.tap(find.byKey(const ValueKey('link-row-l1')));
    await tester.pump();

    expect(find.text("Couldn't open link"), findsOneWidget);
  });

  testWidgets('a launchable link exposes a reachable button in the a11y tree', (
    tester,
  ) async {
    installFakeUrlLauncher();
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Linked Dance',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.video,
            url: 'https://v.example',
            label: 'A video',
          ),
        ],
      ),
    );

    await _pumpDetail(tester, repos, 'd1');
    await expandDanceLinks(tester);

    final semantics = tester.getSemantics(
      find.byKey(const ValueKey('link-row-l1')),
    );
    expect(
      semantics,
      isSemantics(
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        label: 'Open video: A video',
      ),
    );
  });

  group('calling history', () {
    Program program({
      required String id,
      String title = 'Autumn Ball',
      DateTime? eventDate,
      String? venue,
      List<ProgramSlot> slots = const [],
    }) => Program(
      id: id,
      title: title,
      eventDate: eventDate,
      venue: venue,
      slots: slots,
      createdAt: _now,
      updatedAt: _now,
    );

    testWidgets('renders the programs the dance is included in', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          eventDate: DateTime.utc(2026, 10, 3),
          venue: 'Grange Hall',
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 10, 3, 20),
            ),
          ],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.text('Calling history'), findsOneWidget);
      expect(find.byKey(const ValueKey('calling-history-s1')), findsOneWidget);
      expect(find.text('Autumn Ball'), findsOneWidget);
      expect(find.textContaining('Grange Hall'), findsOneWidget);
      expect(find.byKey(const ValueKey('calling-history-empty')), findsNothing);
    });

    testWidgets(
      'by default lists a program even when the slot is not marked performed',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
        // Slot references the dance but performedAt is null — it must STILL
        // appear under the default (non-performed) behavior.
        await repos.programs.create(
          program(
            id: 'p1',
            title: 'Autumn Ball',
            eventDate: DateTime.utc(2026, 10, 3),
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
        );

        await _pumpDetail(tester, repos, 'd1');

        expect(
          find.byKey(const ValueKey('calling-history-s1')),
          findsOneWidget,
        );
        expect(find.text('Autumn Ball'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('calling-history-empty')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'when the require-performed setting is on, a non-performed slot is hidden',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
        // Non-performed slot for d1: hidden when the setting is on.
        await repos.programs.create(
          program(
            id: 'p1',
            title: 'Autumn Ball',
            eventDate: DateTime.utc(2026, 10, 3),
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
        );
        // Performed slot for d1 on another program: stays visible.
        await repos.programs.create(
          program(
            id: 'p2',
            title: 'Winter Feast',
            eventDate: DateTime.utc(2026, 12, 3),
            slots: [
              ProgramSlot(
                id: 's2',
                position: 0,
                danceId: 'd1',
                performedAt: DateTime.utc(2026, 12, 3, 20),
              ),
            ],
          ),
        );

        await _pumpDetail(
          tester,
          repos,
          'd1',
          requirePerformedForHistory: true,
        );

        expect(find.byKey(const ValueKey('calling-history-s1')), findsNothing);
        expect(find.text('Autumn Ball'), findsNothing);
        expect(
          find.byKey(const ValueKey('calling-history-s2')),
          findsOneWidget,
        );
        expect(find.text('Winter Feast'), findsOneWidget);
      },
    );

    testWidgets('toggling the setting live re-runs the calling-history query', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          eventDate: DateTime.utc(2026, 10, 3),
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );

      final requirePerformed = await _pumpDetail(tester, repos, 'd1');

      // Off (default): the non-performed program is listed.
      expect(find.byKey(const ValueKey('calling-history-s1')), findsOneWidget);

      // Turning the setting on must hide it without re-pumping the widget.
      requirePerformed.value = true;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calling-history-s1')), findsNothing);
      // The program still holds the dance, so the section says none counts
      // rather than "not yet included in any program" (#3116).
      expect(
        find.byKey(const ValueKey('calling-history-none-counts')),
        findsOneWidget,
      );

      // Turning it back off restores the program.
      requirePerformed.value = false;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calling-history-s1')), findsOneWidget);
    });

    testWidgets('falls back to the event date when the slot is not performed', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          eventDate: DateTime.utc(2026, 10, 3),
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      final expectedDate = _systemDate(DateTime.utc(2026, 10, 3));
      expect(find.textContaining(expectedDate), findsWidgets);
    });

    testWidgets('shows the empty state when in no program', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
      // A program that does NOT include this dance must not populate history.
      await repos.dances.create(_dance(id: 'other', title: 'Other'));
      await repos.programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'other')],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.text('Calling history'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('calling-history-empty')),
        findsOneWidget,
      );
      expect(find.text('Not yet included in any program.'), findsOneWidget);
    });

    testWidgets(
      'tapping a history row opens the read-focused program summary, not the '
      'edit builder (#830)',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
        await repos.programs.create(
          program(
            id: 'p1',
            title: 'Autumn Ball',
            slots: [
              ProgramSlot(
                id: 's1',
                position: 0,
                danceId: 'd1',
                performedAt: DateTime.utc(2026, 10, 3, 20),
              ),
            ],
          ),
        );

        await _pumpDetail(tester, repos, 'd1');

        await tester.tap(find.byKey(const ValueKey('calling-history-s1')));
        await tester.pumpAndSettle();

        // Mirrors the programs list → summary contract asserted in
        // programs_shell_test.dart: tapping an existing program anywhere in the
        // app lands on the read view, and the builder is reached from there.
        expect(
          find.byType(ProgramSummaryScreen),
          findsOneWidget,
          reason: 'a calling-history row must open the program summary',
        );
        expect(
          find.byType(ProgramEditorScreen),
          findsNothing,
          reason: 'it must not drop the caller straight into the edit builder',
        );

        // Rendered affordances unique to the summary — the builder has neither,
        // so these fail if the destination regresses to the editor.
        expect(find.byKey(const ValueKey('open-builder')), findsOneWidget);
        expect(find.text('Edit program'), findsOneWidget);
        expect(find.byKey(const ValueKey('summary-perform')), findsOneWidget);
        expect(find.text('Perform this program'), findsOneWidget);
      },
    );

    testWidgets('a history row is a11y-reachable', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          // An event date in a DIFFERENT year from performedAt, so the
          // assertions below fail if the row ever prefers the performed stamp
          // over the program's event date (GIG-2, maintainer decision
          // 2026-10-29: the stamp only dates an undated program).
          eventDate: DateTime.utc(2025, 1, 15),
          venue: 'Grange Hall',
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 10, 3, 20),
            ),
          ],
        ),
      );
      final handle = tester.ensureSemantics();

      await _pumpDetail(tester, repos, 'd1');

      final rowFinder = find.byKey(const ValueKey('calling-history-s1'));
      expect(
        tester.getSemantics(rowFinder),
        isSemantics(isButton: true, isFocusable: true, hasTapAction: true),
        reason: 'each history row must be a focusable, tappable button',
      );
      final label = tester.getSemantics(rowFinder).label;
      expect(
        label,
        contains('Open program: Autumn Ball'),
        reason: 'the row label must name the program it opens',
      );
      // The announced date must come from the event date (2025), not when
      // the slot was marked performed (2026).
      final eventDate = _systemDate(DateTime.utc(2025, 1, 15));
      expect(
        label,
        contains(eventDate),
        reason: 'the row label must announce the event date',
      );
      expect(
        label,
        isNot(contains('2026')),
        reason: 'the row must not announce the performed stamp',
      );
      handle.dispose();
    });
  });

  // ── First/second-half calling stats (issue #378) ────────────────────────────
  group('half calling stats', () {
    Program program({
      required String id,
      String title = 'Autumn Ball',
      List<ProgramSlot> slots = const [],
    }) => Program(
      id: id,
      title: title,
      eventDate: DateTime.utc(2026, 10, 3),
      slots: slots,
      createdAt: _now,
      updatedAt: _now,
    );

    testWidgets('renders the half breakdown when the dance has half data', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
      await repos.dances.create(_dance(id: 'd2', title: 'Other'));
      await repos.programs.create(
        program(
          id: 'p1',
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
            ProgramSlot(id: 'sbreak', position: 2, text: Program.breakSlotText),
            ProgramSlot(id: 's3', position: 3, danceId: 'd1'),
          ],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      final summary = find.byKey(const ValueKey('half-calling-stats'));
      expect(summary, findsOneWidget);
      expect(
        find.descendant(
          of: summary,
          matching: find.textContaining('first half'),
        ),
        findsOneWidget,
      );
      // d1 opens the first half and closes the second → both extra stats show.
      expect(
        find.descendant(
          of: summary,
          matching: find.textContaining('opened the first half'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: summary,
          matching: find.textContaining('closed the evening'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('is absent when the dance has no half data (no break)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      // Calling history still renders, but the half summary must not.
      expect(find.byKey(const ValueKey('calling-history-s0')), findsOneWidget);
      expect(find.byKey(const ValueKey('half-calling-stats')), findsNothing);
    });

    testWidgets('exposes a single screen-reader label for the breakdown', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
      await repos.dances.create(_dance(id: 'd2', title: 'Other'));
      await repos.programs.create(
        program(
          id: 'p1',
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 'sbreak', position: 1, text: Program.breakSlotText),
            ProgramSlot(id: 's2', position: 2, danceId: 'd2'),
            ProgramSlot(id: 's3', position: 3, danceId: 'd1'),
          ],
        ),
      );
      final handle = tester.ensureSemantics();

      await _pumpDetail(tester, repos, 'd1');

      final summary = find.byKey(const ValueKey('half-calling-stats'));
      final label = tester.getSemantics(summary).label;
      expect(label, startsWith('Half breakdown:'));
      expect(label, contains('first half'));
      expect(label, contains('second half'));
      handle.dispose();
    });
  });

  // ── Auto cross-reference links (hook / calling notes) ───────────────────────
  group('dance cross-reference links', () {
    testWidgets('a title in calling notes links to that dance and navigates', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'target', title: 'Target Dance', hook: 'target-hook-marker'),
      );
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'Adapted from Target Dance for beginners.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.bySemanticsLabel('Open dance: Target Dance'), findsOneWidget);

      await tester.tap(find.text('Target Dance'));
      await tester.pumpAndSettle();

      expect(find.text('target-hook-marker'), findsOneWidget);
    });

    testWidgets('a title in the hook links and navigates', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'target', title: 'Target Dance', hook: 'target-hook-marker'),
      );
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          hook: 'A cousin of Target Dance.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      await tester.tap(find.text('Target Dance'));
      await tester.pumpAndSettle();

      expect(find.text('target-hook-marker'), findsOneWidget);
    });

    testWidgets('matching is case-insensitive', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'target', title: 'Target Dance', hook: 'target-hook-marker'),
      );
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'see target dance please',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.bySemanticsLabel('Open dance: target dance'), findsOneWidget);
      await tester.tap(find.text('target dance'));
      await tester.pumpAndSettle();
      expect(find.text('target-hook-marker'), findsOneWidget);
    });

    testWidgets('whitespace-only calling notes show no heading', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Blank Notes', callingNotes: '  \n\t \n'),
      );
      await _pumpDetail(tester, repos, 'd1');
      expect(find.text('Blank Notes'), findsWidgets);
      expect(find.text('Calling notes'), findsNothing);
    });

    testWidgets('non-blank calling notes keep their heading and text', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Real Notes', callingNotes: 'Teach by ear'),
      );
      await _pumpDetail(tester, repos, 'd1');
      expect(find.text('Calling notes'), findsOneWidget);
    });

    testWidgets('a title inside a larger word is not linked (word boundary)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'r1', title: 'Reel'));
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'We were Reeling along the hall.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.bySemanticsLabel('Open dance: Reel'), findsNothing);
      expect(find.text('We were Reeling along the hall.'), findsOneWidget);
    });

    testWidgets('longest overlapping title wins', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'short', title: 'Reel'));
      await repos.dances.create(
        _dance(id: 'long', title: 'Reel of Eight', hook: 'long-hook-marker'),
      );
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'Finish with a Reel of Eight at the end.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(
        find.bySemanticsLabel('Open dance: Reel of Eight'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Open dance: Reel'), findsNothing);

      await tester.tap(find.text('Reel of Eight'));
      await tester.pumpAndSettle();
      expect(find.text('long-hook-marker'), findsOneWidget);
    });

    testWidgets('the current dance never links to itself', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Petronella',
          callingNotes: 'Petronella is a classic figure.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.bySemanticsLabel('Open dance: Petronella'), findsNothing);
    });

    testWidgets('each occurrence of a title links', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'Target Dance first, then Target Dance again.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(
        find.bySemanticsLabel('Open dance: Target Dance'),
        findsNWidgets(2),
      );
    });

    testWidgets('multiple distinct titles each link', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'a', title: 'Alpha'));
      await repos.dances.create(_dance(id: 'b', title: 'Beta'));
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'Alpha leads into Beta smoothly.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.bySemanticsLabel('Open dance: Alpha'), findsOneWidget);
      expect(find.bySemanticsLabel('Open dance: Beta'), findsOneWidget);
    });

    testWidgets('notes with no matches render unchanged', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'other', title: 'Zorp'));
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'Plain notes with no references here.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.text('Plain notes with no references here.'), findsOneWidget);
      expect(find.bySemanticsLabel('Open dance: Zorp'), findsNothing);
    });

    testWidgets('a linked title is one accessible link node', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'Adapted from Target Dance.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      final semantics = tester.getSemantics(
        find.bySemanticsLabel('Open dance: Target Dance'),
      );
      expect(
        semantics,
        isSemantics(
          isLink: true,
          isFocusable: true,
          hasTapAction: true,
          label: 'Open dance: Target Dance',
        ),
      );
    });

    testWidgets('titles with special characters are matched and navigate', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'target',
          title: 'Petronella (Fast)',
          hook: 'special-hook-marker',
        ),
      );
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Source Dance',
          callingNotes: 'A variant of Petronella (Fast) works well.',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(
        find.bySemanticsLabel('Open dance: Petronella (Fast)'),
        findsOneWidget,
      );
      await tester.tap(find.text('Petronella (Fast)'));
      await tester.pumpAndSettle();
      expect(find.text('special-hook-marker'), findsOneWidget);
    });
  });

  group('walkthrough section (issue #370)', () {
    testWidgets('whitespace-only walkthrough renders no heading', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Blank Walkthrough Dance',
          walkthrough: '   \n\n \t\n ',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      // A walkthrough that is only whitespace/newlines is trimmed away by the
      // read view, so no section heading (and thus no blank lines) render.
      expect(find.text('Walkthrough'), findsNothing);
    });

    testWidgets('newline-wrapped walkthrough renders trimmed under a heading', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Real Walkthrough Dance',
          walkthrough: '\n\nA1: neighbours balance and swing.\n\n',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      // Heading present for real content, and the body is trimmed so there are
      // no awkward leading/trailing blank lines.
      expect(find.text('Walkthrough'), findsOneWidget);
      expect(find.text('A1: neighbours balance and swing.'), findsOneWidget);
      final body = tester.widget<Text>(
        find.text('A1: neighbours balance and swing.'),
      );
      expect(body.data, 'A1: neighbours balance and swing.');
    });
  });

  testWidgets('rebuilding with a different danceId re-subscribes', (
    tester,
  ) async {
    // The stream is opened once and held in the State, so a rebuild that
    // changes the id has to replace it — otherwise the screen renders one dance
    // while subscribed to another, which is worse than either staleness or
    // churn.
    //
    // Driven through a host that swaps the id on the SAME element, because that
    // is the only way to reach didUpdateWidget: pushing a route or changing a
    // key creates a fresh State and never exercises it.
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Alpha'));
    await repos.dances.create(_dance(id: 'd2', title: 'Beta'));

    final id = ValueNotifier<String>('d1');
    addTearDown(id.dispose);
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(dialect.dispose);
    final requirePerformed = ValueNotifier<bool>(false);
    addTearDown(requirePerformed.dispose);

    await tester.binding.setSurfaceSize(const Size(1200, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(
            notifier: dialect,
            child: RequirePerformedForHistoryScope(
              notifier: requirePerformed,
              // No key: the element must be REUSED across the id change.
              child: ValueListenableBuilder<String>(
                valueListenable: id,
                builder: (_, value, _) => DanceDetailScreen(danceId: value),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsWidgets);

    final stateBefore = tester.state(find.byType(DanceDetailScreen));
    id.value = 'd2';
    await tester.pumpAndSettle();

    expect(find.text('Beta'), findsWidgets);
    expect(find.text('Alpha'), findsNothing);
    // Assert the precondition, not just the conclusion: if the State had been
    // recreated, this would pass without didUpdateWidget existing at all.
    expect(
      tester.state(find.byType(DanceDetailScreen)),
      same(stateBefore),
      reason: 'the same State must have been reused, or this tests nothing',
    );
  });

  group('a failing record read (issue #963)', () {
    // The conversion to a stream made `onError` the ONLY error path on this
    // screen: a `FutureBuilder` surfaces a failure into its snapshot, a
    // subscription hands it to a callback and forgets it if that callback does
    // nothing. Discarding it would leave a screen that silently keeps its last
    // state with nothing logged and nothing shown.
    //
    // A failed read renders its own "couldn't load" body with Retry, apart from
    // "not found", and is still logged so the cause reaches the diagnostic log.

    testWidgets('is logged, and says it could not load rather than not found', (
      tester,
    ) async {
      final sink = _RecordingSink();
      installCaughtErrorLog(sink);
      addTearDown(resetCaughtErrorLogForTesting);

      final db = openWidgetTestDatabase();
      final dances = _FailingDances(db, contraTaxonomy)..failNext = true;
      final repos = CompendiumRepositories(db, contraTaxonomy, dances: dances);
      await repos.dances.create(_dance(id: 'd1', title: 'Alpha'));

      await _pumpDetail(tester, repos, 'd1');

      // Assert the injection actually happened. An injected failure that
      // silently fails to inject is indistinguishable from behaviour that
      // survived it, and would make both assertions below pass for the wrong
      // reason.
      expect(dances.fired, isTrue, reason: 'the injected failure must fire');
      expect(
        sink.sources,
        contains('dance_detail_screen._subscribe'),
        reason: 'a failing record read must reach the diagnostic log',
      );
      expect(
        find.text("Couldn't load this dance. Nothing was changed. Try again."),
        findsOneWidget,
      );
      expect(
        find.text('Dance not found.'),
        findsNothing,
        reason: 'a read failure must not tell the caller their dance is gone',
      );
    });

    testWidgets('Retry reads the dance again', (tester) async {
      final db = openWidgetTestDatabase();
      final dances = _FailingDances(db, contraTaxonomy)..failNext = true;
      final repos = CompendiumRepositories(db, contraTaxonomy, dances: dances);
      await repos.dances.create(_dance(id: 'd1', title: 'Alpha'));

      await _pumpDetail(tester, repos, 'd1');
      expect(dances.fired, isTrue);
      expect(
        find.text("Couldn't load this dance. Nothing was changed. Try again."),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('load-error-retry')));
      await tester.pumpAndSettle();

      expect(
        find.text("Couldn't load this dance. Nothing was changed. Try again."),
        findsNothing,
      );
      expect(find.text('Alpha'), findsWidgets);
    });

    testWidgets('recovers on the next write rather than staying failed', (
      tester,
    ) async {
      // `cancelOnError: false`, asserted rather than asserted-in-a-comment.
      // A failed one-shot future stayed failed until something forced a
      // reload; the subscription survives its own error.
      final db = openWidgetTestDatabase();
      final dances = _FailingDances(db, contraTaxonomy)..failNext = true;
      final repos = CompendiumRepositories(db, contraTaxonomy, dances: dances);
      await repos.dances.create(_dance(id: 'd1', title: 'Alpha'));

      await _pumpDetail(tester, repos, 'd1');
      expect(dances.fired, isTrue);
      expect(
        find.text("Couldn't load this dance. Nothing was changed. Try again."),
        findsOneWidget,
      );

      final stored = await repos.dances.getById('d1');
      await repos.dances.update(stored!.copyWith(title: 'Renamed'));
      await tester.pumpAndSettle();

      expect(find.text('Renamed'), findsWidgets);
      expect(
        find.text("Couldn't load this dance. Nothing was changed. Try again."),
        findsNothing,
      );
    });
  });

  group('unreadable stored lists are surfaced (#1347)', () {
    // Without these the screen could quietly go back to rendering nothing for an
    // undecodable list and the suite would stay green — which is the exact
    // failure #1347 is about, since "nothing rendered" is indistinguishable from
    // "this dance has no figures". Each case asserts the headline AND the
    // reassurance, because the headline alone states a problem without telling
    // the user their content is still there.
    Future<CompendiumRepositories> corrupt(String column, String raw) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Corrupt',
          figures: [Figure(move: 'swing')],
        ),
      );
      await repos.db.customStatement(
        'UPDATE dances SET $column = ? WHERE id = ?',
        [raw, 'd1'],
      );
      return repos;
    }

    testWidgets('an undecodable transcription shows the notice, not an '
        'empty figure area', (tester) async {
      final repos = await corrupt('figures_json', '[{"kind":');

      await _pumpDetail(tester, repos, 'd1');

      expect(find.text("These figures can't be read."), findsOneWidget);
      expect(
        find.textContaining('Nothing has been deleted.'),
        findsOneWidget,
        reason: 'the headline alone does not tell the user the text is kept',
      );
      expect(
        find.byType(FigureTable),
        findsNothing,
        reason: 'the notice replaces the table rather than sitting beside it',
      );
    });

    testWidgets('an undecodable tune list shows the notice under a Tunes '
        'heading', (tester) async {
      final repos = await corrupt('tunes_json', '[1,2,3]');

      await _pumpDetail(tester, repos, 'd1');

      expect(find.text("These tunes can't be read."), findsOneWidget);
      expect(find.textContaining('Nothing has been deleted.'), findsOneWidget);
      expect(
        find.text('Tunes'),
        findsOneWidget,
        reason: 'an unlabelled notice does not say which list is unreadable',
      );
    });

    testWidgets('a healthy dance shows no notice', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Fine',
          figures: [Figure(move: 'swing')],
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.textContaining("can't be read"), findsNothing);
      expect(find.byType(FigureTable), findsOneWidget);
    });
  });
  group("a square's own fields (ADR-007 §8.1)", () {
    testWidgets('show for a square, each only when stated', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Circle Three Quarters').copyWith(
          form: DanceForm.square,
          squareKind: SquareKind.breakPart,
          repeatOrder: SquareRepeatOrder.headsHeadsSidesSides,
          newPartner: SquareNewPartner.other,
          newPartnerText: 'The original corner',
          singing: true,
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.text('Kind of square: Break'), findsOneWidget);
      // Only a main part is sung, so a break's stray flag does not show.
      expect(find.text('Singing call'), findsNothing);
      expect(
        find.text('Repeat order: Heads twice, then sides twice'),
        findsOneWidget,
      );
      // The text an `other` stands for, not the word "Other".
      expect(find.text('New partner: The original corner'), findsOneWidget);
    });

    testWidgets('a free-form square has no phrase headings or phrase '
        'warning, and says it is free form', (tester) async {
      final repos = openTestRepositories();
      final figures = [
        customFigure('Allemande left your corner', beats: 12),
        customFigure('Grand right and left', beats: 8),
      ];
      await repos.dances.create(
        _dance(
          id: 'free',
          title: 'Patter',
          figures: figures,
        ).copyWith(form: DanceForm.square, squareKind: SquareKind.patter),
      );
      await repos.dances.create(
        _dance(
          id: 'phrased',
          title: 'Phrased',
          figures: figures,
        ).copyWith(form: DanceForm.square),
      );

      await _pumpDetail(tester, repos, 'phrased');
      expect(find.text('A1'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dance-detail-free-form')),
        findsNothing,
      );

      await _pumpDetail(tester, repos, 'free');
      expect(find.text('A1'), findsNothing);
      expect(find.text('A2'), findsNothing);
      // The figures still show, each with its count: "(8)", a square's
      // default figure count format (#2231).
      expect(find.textContaining(RegExp(r'^\(\d+\)$')), findsWidgets);
      expect(find.byKey(const ValueKey('warnings-card')), findsNothing);
      expect(
        find.byKey(const ValueKey('dance-detail-free-form')),
        findsOneWidget,
      );
      expect(find.text('Free form'), findsOneWidget);
    });

    testWidgets('a main part shows that it is a singing call', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Sung',
        ).copyWith(form: DanceForm.square, singing: true),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.text('Singing call'), findsOneWidget);
      expect(find.textContaining('Kind of square'), findsNothing);
    });

    testWidgets('a main part with nothing stated shows none', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Plain').copyWith(form: DanceForm.square),
      );

      await _pumpDetail(tester, repos, 'd1');

      for (final key in [
        'square-kind',
        'singing',
        'repeat-order',
        'new-partner',
      ]) {
        expect(find.byKey(ValueKey('dance-detail-$key')), findsNothing);
      }
    });

    testWidgets('another form keeps them but does not show them', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Contra',
        ).copyWith(repeatOrder: SquareRepeatOrder.allFour, singing: true),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(
        find.byKey(const ValueKey('dance-detail-repeat-order')),
        findsNothing,
      );
      expect(find.text('Singing call'), findsNothing);
    });

    testWidgets('the right-hand partner reads in the role terms', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Shadrack').copyWith(
          form: DanceForm.square,
          newPartner: SquareNewPartner.rightHandRole2,
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(find.text('New partner: Right-hand robin'), findsOneWidget);
    });
  });

  group('other titles and the Barnes reference', () {
    testWidgets('show under the title and in their own section', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Money Musk').copyWith(
          form: DanceForm.ecd,
          alternateTitles: ['Monymusk', 'Sir Archibald Grant'],
          barnesReference: 'BIII p. 92',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(
        find.text('Also known as Monymusk; Sir Archibald Grant'),
        findsOneWidget,
      );
      expect(find.text('Barnes books'), findsOneWidget);
      expect(find.text('BIII p. 92'), findsOneWidget);
    });

    testWidgets('the Barnes reference is shown as typed, as the title is, '
        'with discouraged-term conversion on by default', (tester) async {
      // The maintainer, decision sheet question 18: a tune's name in the
      // reference is not reworded.
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Ladies of London').copyWith(
          form: DanceForm.ecd,
          barnesReference: 'B2 p. 9, Ladies of London; Gypsy p. 4',
        ),
      );

      await _pumpDetail(tester, repos, 'd1');

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('dance-barnes-reference')))
            .data,
        'B2 p. 9, Ladies of London; Gypsy p. 4',
      );
    });

    testWidgets('a dance without them shows neither', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Plain'));

      await _pumpDetail(tester, repos, 'd1');

      expect(
        find.byKey(const ValueKey('dance-alternate-titles')),
        findsNothing,
      );
      expect(find.text('Barnes books'), findsNothing);
    });
  });
  group('the floating Edit', () {
    // Not the 320 dp case: there, at 2× text, a row on this page overflows by
    // a few pixels on `main` too, a large-text bug of its own. This group is
    // about the floating button's clearance.
    for (final c in fabClearanceCases.where((c) => c.width >= 390)) {
      testWidgets('never covers the end of the page (${c.name})', (
        tester,
      ) async {
        // Real glyph widths: under the full-em test font, large text overflows
        // rows that fit with the bundled fonts.
        await loadBundledFonts(tester);
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(
            id: 'd1',
            title: 'Long Dance',
            figures: [for (var i = 0; i < 16; i++) Figure(move: 'swing')],
          ),
        );
        await _pumpDetail(tester, repos, 'd1', surfaceSize: Size(c.width, 844));
        await atPhoneSize(
          tester,
          width: c.width,
          scale: c.scale,
          keyboard: c.keyboard,
        );
        await tester.pumpAndSettle();

        // The calling history is the page's last section.
        await expectFabClearsLastRow(
          tester,
          list: find.byType(ListView).first,
          lastRow: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == 'CallingHistorySection',
          ),
        );
      });
    }
  });
}

/// Records the `source` of every logged caught error.
class _RecordingSink implements CrashLogSink {
  final List<String> sources = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) =>
      sources.add(source);
}

/// Fails the next detail-record read, once, then behaves normally.
///
/// Injected through `CompendiumRepositories`' test seam rather than by matching
/// SQL text, so a rename of the method it overrides breaks the build instead of
/// silently ceasing to inject.
class _FailingDances extends DanceRepository {
  _FailingDances(super.db, super.taxonomy);

  bool failNext = false;

  /// Whether the injected failure actually happened.
  bool get fired => _fired;
  bool _fired = false;

  @override
  Future<List<({String id, String title})>> listIdsAndTitles({
    bool includeDeleted = false,
  }) {
    if (failNext) {
      failNext = false;
      _fired = true;
      return Future.error(StateError('injected record read failure'));
    }
    return super.listIdsAndTitles(includeDeleted: includeDeleted);
  }
}

/// Returns a dance with a dangling metadata reference so the compact export
/// handler's user-facing error path is exercised without violating database FKs.
class _DanglingDances extends DanceRepository {
  _DanglingDances(super.db, super.taxonomy, this.danglingDance);

  final Dance danglingDance;

  @override
  Future<Dance?> getById(
    String id, {
    bool includeDeleted = false,
    bool includeDeletedAuthors = false,
  }) async {
    if (id == danglingDance.id) return danglingDance;
    return super.getById(
      id,
      includeDeleted: includeDeleted,
      includeDeletedAuthors: includeDeletedAuthors,
    );
  }
}

/// A [DanceRepository] whose [softDelete] suspends on a gate until [release]
/// is called, so a test can land a second tap inside the write's window.
class _GatedDanceRepository extends DanceRepository {
  _GatedDanceRepository(super.db, super.taxonomy);

  final Completer<void> _gate = Completer<void>();
  int softDeleteCalls = 0;

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<void> softDelete(String id, {required DateTime at}) async {
    softDeleteCalls++;
    await _gate.future;
    await super.softDelete(id, at: at);
  }
}
