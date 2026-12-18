import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/data/perform_text_scale.dart';
import 'package:compendium_app/src/screens/perform_card.dart';
import 'package:compendium_app/src/screens/perform_dance_screen.dart';
import 'package:compendium_app/src/screens/perform_walkthrough_overlay.dart';
import 'package:compendium_app/src/screens/settings_screen.dart'
    show
        kAutoSizePerformKey,
        kPerformCanonicalViewKey,
        kPerformStageModeKey,
        kPerformTextScaleKey,
        kShowIndividualPerformTimerKey;
import 'package:compendium_app/src/theme/app_typography.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';

import 'support/test_repositories.dart';
import 'support/fake_wakelock.dart';
import 'support/l10n_harness.dart';

final _now = DateTime.utc(2026, 1, 1);

final _renderer = FigureRenderer(contraTaxonomy);

Dance _dance({
  String id = 'd1',
  String title = 'Test Dance',
  List<Figure> figures = const [],
  DanceStatus status = DanceStatus.active,
  DanceLevel? level,
  String walkthrough = '',
}) => Dance(
  id: id,
  title: title,
  figures: figures,
  status: status,
  level: level,
  walkthrough: walkthrough,
  createdAt: _now,
  updatedAt: _now,
);

Figure _chain() =>
    Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16});

/// A [SettingsRepository] whose auto-size read blocks until [gate] completes,
/// so a test can deterministically drive the "settings load resolves *after*
/// the user has already acted" race (ROADMAP G.1).
class _GatedSettings extends SettingsRepository {
  _GatedSettings(
    super.db, {
    required this.gate,
    required this.persistedValue,
    this.timerGate,
    this.timerValue,
  });

  final Completer<void> gate;
  final bool persistedValue;
  final Completer<void>? timerGate;
  final bool? timerValue;

  @override
  Future<Object?> get(String key) async {
    if (key == kAutoSizePerformKey) {
      await gate.future;
      return persistedValue;
    }
    if (key == kShowIndividualPerformTimerKey && timerGate != null) {
      await timerGate!.future;
      return timerValue;
    }
    return super.get(key);
  }
}

Future<void> _pumpPerform(
  WidgetTester tester, {
  required Dance dance,
  List<String> authorNames = const [],
  Dialect? activeDialect,
  bool autoSize = false,
  double? manualScale,
  bool? showIndividualPerformTimer,
  Size surfaceSize = const Size(1400, 2400),
  DialectLibraryController? dialectLibrary,
  CompendiumRepositories? repositories,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(activeDialect ?? Dialect.larksRobins);
  addTearDown(notifier.dispose);
  final repos = repositories ?? openTestRepositories();
  await repos.settings.set(kAutoSizePerformKey, autoSize);
  if (manualScale != null) {
    await repos.settings.set(kPerformTextScaleKey, manualScale);
  }
  if (showIndividualPerformTimer != null) {
    await repos.settings.set(
      kShowIndividualPerformTimerKey,
      showIndividualPerformTimer,
    );
  }
  Widget withLibrary(Widget child) => dialectLibrary == null
      ? child
      : DialectLibraryScope(
          libraries: DialectLibraries.withContra(dialectLibrary),
          child: child,
        );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: withLibrary(
          ActiveDialectScope(notifier: notifier, child: child!),
        ),
      ),
      home: PerformDanceScreen(
        dance: dance,
        renderer: _renderer,
        authorNames: authorNames,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpDetail(
  WidgetTester tester,
  CompendiumRepositories repos,
  String danceId, {
  Dialect? activeDialect,
}) async {
  await tester.binding.setSurfaceSize(const Size(1400, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(activeDialect ?? Dialect.larksRobins);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(notifier: notifier, child: child!),
      ),
      home: DanceDetailScreen(danceId: danceId),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(installFakeWakelock);

  testWidgets('unreadable figures keep a single-dance Perform usable', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final dance = Dance(
      id: 'unreadable',
      title: 'Unreadable fixture',
      figuresSource: const UnreadableFigures('[{"synthetic":'),
      callingNotes: 'Keep this calling cue',
      status: DanceStatus.active,
      createdAt: _now,
      updatedAt: _now,
    );
    await _pumpPerform(tester, dance: dance, autoSize: true);
    expect(find.text("These figures can't be read."), findsOneWidget);
    expect(
      find.bySemanticsLabel("These figures can't be read."),
      findsOneWidget,
    );
    expect(find.text('No figures yet.'), findsNothing);
    expect(find.text('Keep this calling cue'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('the card pointer opens the single-dance walkthrough overlay', (
    tester,
  ) async {
    final dance = Dance(
      id: 'prose',
      title: 'Prose fixture',
      walkthrough: 'Slow circle left',
      status: DanceStatus.active,
      createdAt: _now,
      updatedAt: _now,
    );
    await _pumpPerform(tester, dance: dance);
    expect(find.byType(PerformWalkthroughOverlay), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('perform-card-show-walkthrough')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
  });

  group('AppBar responsive overflow (issue #433)', () {
    // The single-dance Perform toolbar shares the responsive overflow with the
    // program view: on narrow phones secondary actions collapse into a "More
    // actions" overflow while the stage-mode toggle and dialect quick-switch
    // stay inline; the full set shows inline on wide layouts. Mount
    // DialectLibraryScope so the quick-switch renders.

    Future<DialectLibraryController> loadedLibrary() async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      final controller = DialectLibraryController(repos.settings);
      await controller.load();
      addTearDown(controller.dispose);
      return controller;
    }

    Future<void> pumpFullSet(WidgetTester tester, Size size) async {
      await _pumpPerform(
        tester,
        dance: _dance(figures: [_chain()]),
        surfaceSize: size,
        dialectLibrary: await loadedLibrary(),
      );
    }

    const inlineSecondaryKeys = [
      'perform-metronome',
      'decrease-text-size',
      'increase-text-size',
      'perform-autosize-toggle',
    ];
    const overflowItemKeys = [
      'perform-metronome-menu',
      'decrease-text-size-menu',
      'increase-text-size-menu',
      'perform-autosize-toggle-menu',
    ];

    for (final width in const [360.0, 430.0]) {
      testWidgets(
        'collapses secondary actions with no overflow at ${width.toInt()}px',
        (tester) async {
          await pumpFullSet(tester, Size(width, 900));

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('perform-stage-toggle')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('dialect-quick-switch')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('perform-overflow-menu')),
            findsOneWidget,
          );
          for (final key in inlineSecondaryKeys) {
            expect(
              find.byKey(ValueKey(key)),
              findsNothing,
              reason: '$key should be collapsed into the overflow menu',
            );
          }

          await tester.tap(find.byKey(const ValueKey('perform-overflow-menu')));
          await tester.pumpAndSettle();
          for (final key in overflowItemKeys) {
            expect(
              find.byKey(ValueKey(key)),
              findsOneWidget,
              reason: '$key should be reachable via the overflow menu',
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('shows the full action set inline on a wide tablet', (
      tester,
    ) async {
      await pumpFullSet(tester, const Size(1024, 1366));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('perform-overflow-menu')), findsNothing);
      expect(
        find.byKey(const ValueKey('dialect-quick-switch')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('perform-stage-toggle')),
        findsOneWidget,
      );
      for (final key in inlineSecondaryKeys) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
    });
  });

  testWidgets('renders title, author, and a figure with the active dialect', (
    tester,
  ) async {
    await _pumpPerform(
      tester,
      dance: _dance(title: 'Midwest Folklore', figures: [_chain()]),
      authorNames: const ['Gene Hubert'],
    );

    expect(find.text('Midwest Folklore'), findsOneWidget);
    expect(find.text('Gene Hubert'), findsOneWidget);
    // Section header derived from the phrase structure.
    expect(find.text('A1'), findsOneWidget);
    // Larks/Robins preset: role2s -> robins.
    expect(find.text('robins chain'), findsOneWidget);
  });

  testWidgets(
    'renders figure rows and section headers in Atkinson, title in Fraunces',
    (tester) async {
      await _pumpPerform(
        tester,
        dance: _dance(title: 'Midwest Folklore', figures: [_chain()]),
        authorNames: const ['Gene Hubert'],
      );

      // Perform is the accessibility-critical surface: the distance-read body
      // (figure rows + phrase section headers) must render in the Atkinson
      // Hyperlegible face, not the Fraunces serif (§1c).
      final figureStyle = tester.widget<Text>(find.text('robins chain')).style;
      expect(figureStyle?.fontFamily, AppTypography.bodyFamily);

      final sectionStyle = tester.widget<Text>(find.text('A1')).style;
      expect(sectionStyle?.fontFamily, AppTypography.bodyFamily);

      final authorStyle = tester.widget<Text>(find.text('Gene Hubert')).style;
      expect(authorStyle?.fontFamily, AppTypography.bodyFamily);

      // The dance title keeps Fraunces for brand identity.
      final titleStyle = tester
          .widget<Text>(find.byKey(const ValueKey('perform-title')))
          .style;
      expect(titleStyle?.fontFamily, AppTypography.displayFamily);
    },
  );

  testWidgets('figure line announces the verbose form to assistive tech', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pumpPerform(
      tester,
      dance: _dance(
        figures: [
          Figure(
            move: 'allemande',
            params: {'hand': 'left', 'travel': 1.5, 'beats': 8},
          ),
        ],
      ),
    );

    // The large-print card keeps the terse, glyph-bearing text on screen.
    expect(find.text('neighbor allemande left 1½'), findsOneWidget);

    // Assistive tech hears the spoken-friendly expansion, glyph-free, as the
    // figure line's single merged semantics label.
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

  testWidgets('offers no separate canonical-terms toggle', (tester) async {
    await _pumpPerform(tester, dance: _dance(figures: [_chain()]));

    // Canonical wording is a choice in the dialect quick-switch instead.
    expect(find.byKey(const ValueKey('perform-dialect-toggle')), findsNothing);
    expect(find.text('robins chain'), findsOneWidget);
  });

  testWidgets('Canonical in the quick-switch is local to this performance', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.ensureMigrated();
    final library = DialectLibraryController(repos.settings);
    await library.load();
    addTearDown(library.dispose);
    final before = {
      for (final key in dialectSettingKeys) key: await repos.settings.get(key),
    };
    await _pumpPerform(
      tester,
      dance: _dance(figures: [_chain()]),
      dialectLibrary: library,
    );

    await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('dialect-quick-switch-${Dialect.canonical.name}')),
    );
    await tester.pumpAndSettle();

    expect(library.activeName, isNull);
    expect({
      for (final key in dialectSettingKeys) key: await repos.settings.get(key),
    }, before);
    expect(find.text('role2s chain'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpPerform(
      tester,
      dance: _dance(figures: [_chain()]),
      dialectLibrary: library,
    );
    expect(find.text('robins chain'), findsOneWidget);
  });

  testWidgets('the canonical dialect renders canonical tokens', (tester) async {
    await _pumpPerform(
      tester,
      dance: _dance(figures: [_chain()]),
      activeDialect: Dialect.canonical,
    );

    expect(find.byKey(const ValueKey('perform-dialect-toggle')), findsNothing);
    // Canonical tokens render verbatim.
    expect(find.text('role2s chain'), findsOneWidget);
  });

  testWidgets('a single-dance session resolves library edits and stale menu '
      'choices without persisting', (tester) async {
    final repos = openTestRepositories();
    final library = DialectLibraryController(repos.settings);
    await library.load();
    addTearDown(library.dispose);
    await library.upsert(Dialect.leadsFollows.copyWith(name: 'Mine'));
    await _pumpPerform(
      tester,
      dance: _dance(figures: [_chain()]),
      dialectLibrary: library,
    );
    Future<void> pick(String name) async {
      await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('dialect-quick-switch-$name')));
      await tester.pumpAndSettle();
    }

    await pick('Mine');
    expect(find.text('follows chain'), findsOneWidget);
    await library.upsert(
      Dialect(name: 'Mine', roles: const {'role2': RoleTerm('wren')}),
    );
    await tester.pumpAndSettle();
    expect(find.text('wrens chain'), findsOneWidget);
    await library.rename('Mine', 'Renamed');
    await tester.pumpAndSettle();
    expect(find.text('robins chain'), findsOneWidget);
    await pick('Renamed');
    expect(find.text('wrens chain'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
    await tester.pumpAndSettle();
    await library.delete('Renamed');
    final before = {
      for (final key in dialectSettingKeys) key: await repos.settings.get(key),
    };
    await tester.pumpAndSettle();
    // The menu was built before deletion. Selecting its stale name must not
    // revive that dialect or write a dangling active reference.
    await tester.tap(
      find.byKey(const ValueKey('dialect-quick-switch-Renamed')),
    );
    await tester.pumpAndSettle();
    expect(find.text('robins chain'), findsOneWidget);
    expect(library.activeName, isNull);
    expect({
      for (final key in dialectSettingKeys) key: await repos.settings.get(key),
    }, before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('size control increases and decreases the applied text scale', (
    tester,
  ) async {
    await _pumpPerform(
      tester,
      dance: _dance(title: 'Fizz', figures: [_chain()]),
    );

    final titleFinder = find.byKey(const ValueKey('perform-title'));
    final baseWidth = tester.getSize(titleFinder).width;

    await tester.tap(find.byKey(const ValueKey('increase-text-size')));
    await tester.pumpAndSettle();
    final largerWidth = tester.getSize(titleFinder).width;
    expect(largerWidth, greaterThan(baseWidth));

    await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
    await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
    await tester.pumpAndSettle();
    final smallerWidth = tester.getSize(titleFinder).width;
    expect(smallerWidth, lessThan(baseWidth));
  });

  testWidgets('shows status banner for a non-active dance', (tester) async {
    await _pumpPerform(tester, dance: _dance(status: DanceStatus.broken));
    expect(find.text('Broken'), findsOneWidget);
  });

  testWidgets('shows banners for draft and variation dances', (tester) async {
    for (final status in [DanceStatus.draft, DanceStatus.variation]) {
      await _pumpPerform(tester, dance: _dance(status: status));
      expect(
        find.text(status.name == 'draft' ? 'Draft' : 'Variation'),
        findsOneWidget,
      );
    }
  });

  testWidgets('opens in the dark-stage high-contrast theme by default', (
    tester,
  ) async {
    await _pumpPerform(tester, dance: _dance(figures: [_chain()]));

    final scheme = Theme.of(
      tester.element(find.byType(PerformCard)),
    ).colorScheme;
    expect(scheme, AppColorSchemes.highContrast);
    expect(scheme.brightness, Brightness.dark);
    expect(scheme.surface, AppColorSchemes.highContrast.surface);
  });

  testWidgets('stage toggle falls back to the ambient theme and back', (
    tester,
  ) async {
    await _pumpPerform(tester, dance: _dance(figures: [_chain()]));

    // Default on: stage theme.
    expect(
      Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
      AppColorSchemes.highContrast,
    );

    // Toggle off -> the ambient MaterialApp (light) theme applies.
    await tester.tap(find.byKey(const ValueKey('perform-stage-toggle')));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
      isNot(AppColorSchemes.highContrast),
    );

    // Toggle back on -> stage restored.
    await tester.tap(find.byKey(const ValueKey('perform-stage-toggle')));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
      AppColorSchemes.highContrast,
    );
  });

  testWidgets('stage toggle is keyboard/AT-reachable with on/off state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await _pumpPerform(tester, dance: _dance(figures: [_chain()]));

    final toggle = find.byKey(const ValueKey('perform-stage-toggle'));
    // Default on: focusable, tappable button announcing its toggled state.
    expect(
      tester.getSemantics(toggle),
      isSemantics(
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasToggledState: true,
        isToggled: true,
      ),
      reason: 'stage toggle must announce its on state',
    );

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(toggle),
      isSemantics(
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasToggledState: true,
        isToggled: false,
      ),
      reason: 'stage toggle must announce its off state after tapping',
    );

    handle.dispose();
  });

  testWidgets('exit and size controls are keyboard- and AT-reachable', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await _pumpPerform(tester, dance: _dance(figures: [_chain()]));

    // Each control must expose a tap action, an accessible name (via its
    // tooltip — the standard icon-button pattern; a redundant Semantics label
    // would double-announce), and be focusable — not merely have a non-null
    // onPressed.
    for (final (key, label) in const [
      ('exit-perform', 'Exit Perform mode'),
      ('decrease-text-size', 'Decrease text size'),
      ('increase-text-size', 'Increase text size'),
    ]) {
      expect(
        tester.getSemantics(find.byKey(ValueKey(key))),
        isSemantics(
          tooltip: label,
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
        ),
        reason: '$key must be labelled, focusable, and tappable',
      );
    }

    handle.dispose();
  });

  testWidgets('detail "Perform this dance" action navigates to the view', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Perform Me'));

    await _pumpDetail(tester, repos, 'd1');

    await tester.tap(find.byKey(const ValueKey('perform-dance')));
    await tester.pumpAndSettle();

    expect(find.byType(PerformDanceScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('perform-title')), findsOneWidget);
  });

  testWidgets('exit control returns to the detail screen', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Perform Me'));

    await _pumpDetail(tester, repos, 'd1');

    await tester.tap(find.byKey(const ValueKey('perform-dance')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformDanceScreen), findsOneWidget);

    // Exit is guarded (#612, sibling of #434): the close control asks to
    // confirm first.
    await tester.tap(find.byKey(const ValueKey('exit-perform')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
    await tester.pumpAndSettle();

    expect(find.byType(PerformDanceScreen), findsNothing);
    expect(find.byType(DanceDetailScreen), findsOneWidget);
  });

  testWidgets('exit dialog does not promise a resume (no resume state)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Perform Me'));

    await _pumpDetail(tester, repos, 'd1');
    await tester.tap(find.byKey(const ValueKey('perform-dance')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exit-perform')));
    await tester.pumpAndSettle();

    final dialog = find.byKey(const ValueKey('perform-exit-dialog'));
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.textContaining('resume')),
      findsNothing,
    );
    expect(
      find.descendant(of: dialog, matching: find.textContaining('fresh')),
      findsOneWidget,
    );
  });

  testWidgets('a stray single tap on the exit control does not leave Perform', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Perform Me'));

    await _pumpDetail(tester, repos, 'd1');

    await tester.tap(find.byKey(const ValueKey('perform-dance')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformDanceScreen), findsOneWidget);

    // A single tap surfaces the confirmation instead of dropping out.
    await tester.tap(find.byKey(const ValueKey('exit-perform')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsOneWidget);
    expect(find.byType(PerformDanceScreen), findsOneWidget);

    // Choosing "Keep performing" dismisses the guard and stays in Perform.
    await tester.tap(find.byKey(const ValueKey('perform-exit-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsNothing);
    expect(find.byType(PerformDanceScreen), findsOneWidget);
  });

  testWidgets('rapid double-tap on the exit control shows only one dialog', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Perform Me'));

    await _pumpDetail(tester, repos, 'd1');

    await tester.tap(find.byKey(const ValueKey('perform-dance')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformDanceScreen), findsOneWidget);

    // Two rapid taps, before the first dialog has finished animating in
    // (issue #612 review follow-up): the re-entrancy guard must ensure only
    // one confirmation dialog is ever stacked.
    await tester.tap(find.byKey(const ValueKey('exit-perform')));
    await tester.tap(find.byKey(const ValueKey('exit-perform')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsOneWidget);

    // Confirming pops exactly one screen — back to the detail screen, not
    // past it into some other route a stacked second dialog might reach.
    await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformDanceScreen), findsNothing);
    expect(find.byType(DanceDetailScreen), findsOneWidget);
  });

  group('individual elapsed timer (issue #1185)', () {
    testWidgets('is visible and advances by one second by default', (
      tester,
    ) async {
      await _pumpPerform(tester, dance: _dance(figures: [_chain()]));

      expect(find.text('0:00'), findsOneWidget);
      final card = tester.widget<PerformCard>(find.byType(PerformCard));

      await tester.pump(const Duration(seconds: 1));

      expect(find.text('0:01'), findsOneWidget);
      expect(tester.widget<PerformCard>(find.byType(PerformCard)), same(card));
    });

    testWidgets('pause freezes and resume restarts the counter', (
      tester,
    ) async {
      await _pumpPerform(tester, dance: _dance(figures: [_chain()]));

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:01'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('perform-individual-timer-pause')),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('0:01'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('perform-individual-timer-pause')),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:02'), findsOneWidget);
    });

    testWidgets('pause control exposes its toggled state to assistive tech', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await _pumpPerform(tester, dance: _dance(figures: [_chain()]));
        final pause = find.byKey(
          const ValueKey('perform-individual-timer-pause'),
        );

        expect(
          tester.getSemantics(pause),
          isSemantics(
            isButton: true,
            hasTapAction: true,
            hasToggledState: true,
            isToggled: false,
          ),
        );

        await tester.tap(pause);
        await tester.pump();
        expect(
          tester.getSemantics(pause),
          isSemantics(
            isButton: true,
            hasTapAction: true,
            hasToggledState: true,
            isToggled: true,
          ),
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets('waits for the setting and stays absent when opted out', (
      tester,
    ) async {
      final timerGate = Completer<void>();
      final db = openWidgetTestDatabase();
      final repos = CompendiumRepositories(
        db,
        contraTaxonomy,
        settings: _GatedSettings(
          db,
          gate: Completer<void>()..complete(),
          persistedValue: true,
          timerGate: timerGate,
          timerValue: false,
        ),
      );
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
          home: PerformDanceScreen(dance: _dance(), renderer: _renderer),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('perform-individual-elapsed')),
        findsNothing,
      );
      timerGate.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('perform-individual-elapsed')),
        findsNothing,
      );
    });

    testWidgets('starts only after a delayed enabled setting resolves', (
      tester,
    ) async {
      final timerGate = Completer<void>();
      final db = openWidgetTestDatabase();
      final repos = CompendiumRepositories(
        db,
        contraTaxonomy,
        settings: _GatedSettings(
          db,
          gate: Completer<void>()..complete(),
          persistedValue: true,
          timerGate: timerGate,
          timerValue: true,
        ),
      );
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
          home: PerformDanceScreen(dance: _dance(), renderer: _renderer),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('perform-individual-elapsed')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 2));
      timerGate.complete();
      await tester.pump();
      expect(
        find.byKey(const ValueKey('perform-individual-elapsed')),
        findsOneWidget,
      );
      expect(find.text('0:00'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:01'), findsOneWidget);
    });

    testWidgets('does not update after leaving Perform', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Perform Me'));
      await _pumpDetail(tester, repos, 'd1');

      await tester.tap(find.byKey(const ValueKey('perform-dance')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exit-perform')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
      await tester.pumpAndSettle();

      expect(find.byType(PerformDanceScreen), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  });

  group('auto-size (ROADMAP G.1)', () {
    testWidgets(
      'grows the text beyond the manual default to fill the viewport',
      (tester) async {
        await _pumpPerform(
          tester,
          dance: _dance(title: 'Fizz', figures: [_chain()]),
          autoSize: true,
        );

        // A short dance on a large surface auto-scales beyond the manual
        // large-print default (the effective text scaler at the title, over
        // the unit system scale used in tests, exceeds kPerformDefaultScale).
        final titleElement = tester.element(
          find.byKey(const ValueKey('perform-title')),
        );
        final effectiveScale = MediaQuery.of(titleElement).textScaler.scale(1);
        expect(effectiveScale, greaterThan(kPerformDefaultScale));
      },
    );

    testWidgets('chooses a larger scale on a taller viewport', (tester) async {
      final titleFinder = find.byKey(const ValueKey('perform-title'));
      final dance = _dance(
        title: 'Fizz',
        figures: [_chain(), _chain(), _chain(), _chain()],
      );

      await _pumpPerform(
        tester,
        dance: dance,
        autoSize: true,
        surfaceSize: const Size(1400, 900),
      );
      final shortWidth = tester.getSize(titleFinder).width;

      await _pumpPerform(
        tester,
        dance: dance,
        autoSize: true,
        surfaceSize: const Size(1400, 2400),
      );
      final tallWidth = tester.getSize(titleFinder).width;

      expect(tallWidth, greaterThan(shortWidth));
    });

    testWidgets('a long dance on a small screen scrolls without overflowing', (
      tester,
    ) async {
      await _pumpPerform(
        tester,
        dance: _dance(
          title: 'A very long dance indeed',
          figures: List.filled(12, _chain()),
        ),
        autoSize: true,
        surfaceSize: const Size(400, 300),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsWidgets);
    });

    testWidgets('A+ steps from the displayed fit and A- reverses it', (
      tester,
    ) async {
      await _pumpPerform(
        tester,
        dance: _dance(title: 'Fizz', figures: [_chain()]),
        autoSize: true,
      );

      double scale() => MediaQuery.textScalerOf(
        tester.element(find.textContaining('robins chain').first),
      ).scale(1);
      final fitted = scale();
      expect(fitted, greaterThan(kPerformDefaultScale + kPerformScaleStep));
      await tester.tap(find.byKey(const ValueKey('increase-text-size')));
      await tester.pumpAndSettle();
      expect(scale(), closeTo(fitted + kPerformScaleStep, 0.001));
      await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
      await tester.pumpAndSettle();
      expect(scale(), closeTo(fitted, 0.001));
      await tester.tap(find.byKey(const ValueKey('perform-autosize-toggle')));
      await tester.pumpAndSettle();
      expect(scale(), closeTo(fitted, 0.001));
      expect(
        tester.widget<PerformCard>(find.byType(PerformCard)).scaleOverride,
        isNull,
      );
    });

    testWidgets(
      'A- steps below the saved size without clamping to manual min',
      (tester) async {
        await _pumpPerform(
          tester,
          dance: _dance(
            title: 'Long card',
            figures: List.generate(8, (_) => _chain()),
          ),
          autoSize: true,
          manualScale: 3,
          surfaceSize: const Size(1024, 768),
        );
        final cue = find.textContaining('robins chain').first;
        double scale() => MediaQuery.textScalerOf(tester.element(cue)).scale(1);
        final fitted = scale();
        expect(fitted, lessThan(3));
        final floor = performMinAutoScale(
          bodyFontSize: Theme.of(
            tester.element(cue),
          ).textTheme.bodyLarge!.fontSize!,
          cardFontSize: AppTypography.performBody.fontSize!,
        );
        final expected = (fitted - kPerformScaleStep).clamp(
          floor,
          double.infinity,
        );
        expect(expected, lessThan(kPerformMinScale));
        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.pumpAndSettle();
        expect(scale(), closeTo(expected, 0.001));
        await tester.tap(find.byKey(const ValueKey('increase-text-size')));
        await tester.pumpAndSettle();
        expect(scale(), closeTo(expected + kPerformScaleStep, 0.001));
        final repos = RepositoriesScope.of(
          tester.element(find.byType(PerformDanceScreen)),
        );
        expect(await repos.settings.get(kPerformTextScaleKey), 3);
      },
    );

    testWidgets('auto adjustment stops at the readability floor and scrolls', (
      tester,
    ) async {
      await _pumpPerform(
        tester,
        dance: _dance(figures: List.generate(30, (_) => _chain())),
        autoSize: true,
        surfaceSize: const Size(1024, 500),
      );
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('decrease-text-size')),
            )
            .onPressed,
        isNull,
      );
      final scroll = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(PerformCard),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      await tester.tap(find.byKey(const ValueKey('increase-text-size')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('decrease-text-size')),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('decrease-text-size')),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('auto-size toggle is AT-reachable and reflects its state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpPerform(
        tester,
        dance: _dance(figures: [_chain()]),
        autoSize: true,
      );

      final toggle = find.byKey(const ValueKey('perform-autosize-toggle'));
      expect(
        tester.getSemantics(toggle),
        isSemantics(
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
          hasToggledState: true,
          isToggled: true,
        ),
        reason: 'auto-size toggle must announce its on state',
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(toggle),
        isSemantics(
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
          hasToggledState: true,
          isToggled: false,
        ),
        reason: 'auto-size toggle must announce its off state after tapping',
      );
      handle.dispose();
    });

    testWidgets(
      'a toggle before the persisted load resolves wins (no clobber)',
      (tester) async {
        final handle = tester.ensureSemantics();
        // Dispose inside the body (not addTearDown): flutter_test's
        // end-of-test semantics-handle check runs *before* tearDown callbacks,
        // so a deferred dispose would trip "SemanticsHandle was active". The
        // try/finally still releases it if an expect() throws early.
        try {
          await tester.binding.setSurfaceSize(const Size(1400, 2400));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          // Persisted value is ON, but the read is gated so it stays in-flight
          // while the user acts.
          final gate = Completer<void>();
          final db = openWidgetTestDatabase();
          final repos = CompendiumRepositories(
            db,
            contraTaxonomy,
            settings: _GatedSettings(db, gate: gate, persistedValue: true),
          );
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
              home: PerformDanceScreen(
                dance: _dance(figures: [_chain()]),
                renderer: _renderer,
              ),
            ),
          );
          // One frame: the screen is up and its settings read is pending on the
          // gate; auto-size shows its on-by-default state.
          await tester.pump();

          final toggle = find.byKey(const ValueKey('perform-autosize-toggle'));
          await tester.tap(toggle);
          await tester.pump();
          expect(
            tester.getSemantics(toggle),
            isSemantics(isToggled: false),
            reason: 'user turned auto-size off before the load resolved',
          );

          // Now let the persisted (on) value arrive late. The guard must keep
          // the user's off choice rather than clobbering it back on.
          gate.complete();
          await tester.pumpAndSettle();
          expect(
            tester.getSemantics(toggle),
            isSemantics(isToggled: false),
            reason: 'a late persisted load must not override an in-view action',
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets('the tap-tempo button opens the metronome sheet', (
      tester,
    ) async {
      await _pumpPerform(tester, dance: _dance());

      await tester.tap(find.byKey(const ValueKey('perform-metronome')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('tap-tempo-target')), findsOneWidget);
      expect(find.text('Tap to set tempo'), findsOneWidget);
    });
  });

  group('a11y prefs persistence (issue #449)', () {
    // Builds the Perform view against a caller-supplied repositories instance so
    // a test can seed the settings store first (restore) or read it back after
    // interacting (write-through). Mirrors [_pumpPerform] but shares one store.
    Future<void> pumpWith(
      WidgetTester tester,
      CompendiumRepositories repos, {
      required Dance dance,
      Dialect? activeDialect,
    }) async {
      await tester.binding.setSurfaceSize(const Size(1400, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final notifier = ValueNotifier<Dialect>(
        activeDialect ?? Dialect.larksRobins,
      );
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: notifier, child: child!),
          ),
          home: PerformDanceScreen(dance: dance, renderer: _renderer),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('restores persisted stage mode on entry, and ignores a '
        'canonical view saved by an older version', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kAutoSizePerformKey, false);
      await repos.settings.set(kPerformStageModeKey, false);
      // Older versions had a "Show canonical terms" toggle and persisted it.
      // With the toggle gone, honoring it would strand the caller in
      // canonical wording with no control to leave it.
      await repos.settings.set(kPerformCanonicalViewKey, true);

      await pumpWith(tester, repos, dance: _dance(figures: [_chain()]));

      // Stage mode restored OFF -> the ambient (non-stage) theme applies.
      expect(
        Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
        isNot(AppColorSchemes.highContrast),
      );
      // The dialect's wording, not canonical tokens.
      expect(find.text('robins chain'), findsOneWidget);
      expect(find.text('role2s chain'), findsNothing);
    });

    testWidgets('restores a persisted manual text scale on entry', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(kAutoSizePerformKey, false);
      await repos.settings.set(
        kPerformTextScaleKey,
        kPerformDefaultScale + 2 * kPerformScaleStep,
      );

      await pumpWith(
        tester,
        repos,
        dance: _dance(title: 'Fizz', figures: [_chain()]),
      );

      // Manual mode with an empty store renders at exactly the default scale,
      // so a restored larger scale must read above the default.
      final restoredScale = MediaQuery.of(
        tester.element(find.byKey(const ValueKey('perform-title'))),
      ).textScaler.scale(1);
      expect(restoredScale, greaterThan(kPerformDefaultScale));
    });

    testWidgets('applies defaults and does not crash when the store is empty', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await pumpWith(tester, repos, dance: _dance(figures: [_chain()]));

      expect(tester.takeException(), isNull);
      // Stage on by default.
      expect(
        Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
        AppColorSchemes.highContrast,
      );
      // Active-dialect tokens.
      expect(find.text('robins chain'), findsOneWidget);
      expect(find.text('role2s chain'), findsNothing);
    });

    testWidgets('writes each pref through to the settings store on change', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(kAutoSizePerformKey, false);

      await pumpWith(tester, repos, dance: _dance(figures: [_chain()]));

      await tester.tap(find.byKey(const ValueKey('perform-stage-toggle')));
      await tester.pumpAndSettle();
      expect(await repos.settings.get(kPerformStageModeKey), isFalse);

      await tester.tap(find.byKey(const ValueKey('increase-text-size')));
      await tester.pumpAndSettle();
      final storedScale = await repos.settings.get(kPerformTextScaleKey);
      expect(storedScale, isA<num>());
      expect(
        (storedScale as num).toDouble(),
        greaterThan(kPerformDefaultScale),
      );
    });
  });

  group('walkthrough overlay (issue #370)', () {
    testWidgets('no toggle is shown when the dance has no walkthrough', (
      tester,
    ) async {
      await _pumpPerform(tester, dance: _dance(figures: [_chain()]));
      expect(
        find.byKey(const ValueKey('perform-walkthrough-toggle')),
        findsNothing,
      );
    });

    testWidgets('toggling shows then hides the walkthrough overlay', (
      tester,
    ) async {
      await _pumpPerform(
        tester,
        dance: _dance(
          figures: [_chain()],
          walkthrough: 'A1: neighbours balance and swing.',
        ),
      );

      final toggle = find.byKey(const ValueKey('perform-walkthrough-toggle'));
      expect(toggle, findsOneWidget);
      // Off by default: the overlay is absent until requested.
      expect(find.byType(PerformWalkthroughOverlay), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
      expect(find.text('A1: neighbours balance and swing.'), findsOneWidget);

      // Closing from within the overlay hides it again.
      await tester.tap(find.byKey(const ValueKey('perform-walkthrough-close')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformWalkthroughOverlay), findsNothing);
    });

    testWidgets(
      'overlay is a sibling of the card, never inside its auto-size subtree',
      (tester) async {
        // The overlay must not participate in PerformCard's _FitToHeight
        // measurement (#370/#527): assert it is NOT a descendant of the card
        // even with auto-size on, so surfacing it can never shrink the notation.
        await _pumpPerform(
          tester,
          autoSize: true,
          dance: _dance(
            figures: [_chain()],
            walkthrough: 'A1: neighbours balance and swing.',
          ),
        );

        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(PerformCard),
            matching: find.byType(PerformWalkthroughOverlay),
          ),
          findsNothing,
        );
      },
    );

    // F7 (#3117): the walkthrough is drawn at the dance's current text size
    // and A−/A+ while it is open size both; an adjustment made while it is
    // open on an auto-fitting card is undone when it closes.
    group('follows the card text size (#3117 F7)', () {
      const walkthrough = 'A1: neighbours balance and swing.';
      double scaleOf(WidgetTester tester, Finder finder) =>
          MediaQuery.textScalerOf(tester.element(finder)).scale(1);
      Finder walkthroughText() => find.descendant(
        of: find.byType(PerformWalkthroughOverlay),
        matching: find.text(walkthrough),
      );
      final cardTitle = find.byKey(const ValueKey('perform-title'));
      Future<void> open(WidgetTester tester) async {
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('with auto-size off', (tester) async {
        await _pumpPerform(
          tester,
          manualScale: 1.8,
          dance: _dance(figures: [_chain()], walkthrough: walkthrough),
        );
        await open(tester);
        expect(scaleOf(tester, walkthroughText()), closeTo(1.8, 1e-9));
        await tester.tap(find.byKey(const ValueKey('increase-text-size')));
        await tester.pumpAndSettle();
        expect(scaleOf(tester, cardTitle), closeTo(2.0, 1e-9));
        expect(scaleOf(tester, walkthroughText()), closeTo(2.0, 1e-9));
      });

      testWidgets('auto-size turned back on while it is open is restored '
          'after a later adjustment', (tester) async {
        await _pumpPerform(
          tester,
          autoSize: true,
          dance: _dance(figures: [_chain()], walkthrough: walkthrough),
        );
        final toggle = find.byKey(const ValueKey('perform-autosize-toggle'));
        bool fitting() => tester.widget<IconButton>(toggle).isSelected!;
        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.pumpAndSettle();
        await open(tester);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        final fitted = scaleOf(tester, cardTitle);
        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.pumpAndSettle();
        expect(fitting(), isFalse);
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-close')),
        );
        await tester.pumpAndSettle();
        expect(fitting(), isTrue);
        expect(scaleOf(tester, cardTitle), closeTo(fitted, 1e-9));
      });

      testWidgets('with auto-size on, restored on dismiss, nothing persisted', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await _pumpPerform(
          tester,
          autoSize: true,
          manualScale: 1.8,
          repositories: repos,
          dance: _dance(figures: [_chain()], walkthrough: walkthrough),
        );
        final toggle = find.byKey(const ValueKey('perform-autosize-toggle'));
        bool fitting() => tester.widget<IconButton>(toggle).isSelected!;
        await open(tester);
        final fitted = scaleOf(tester, cardTitle);
        expect(scaleOf(tester, walkthroughText()), closeTo(fitted, 1e-9));

        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.pumpAndSettle();
        final adjusted = scaleOf(tester, cardTitle);
        expect(adjusted, lessThan(fitted));
        expect(fitting(), isFalse);
        expect(scaleOf(tester, walkthroughText()), closeTo(adjusted, 1e-9));

        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-close')),
        );
        await tester.pumpAndSettle();
        expect(fitting(), isTrue);
        expect(scaleOf(tester, cardTitle), closeTo(fitted, 1e-9));
        expect(await repos.settings.get(kPerformTextScaleKey), 1.8);
        expect(await repos.settings.get(kAutoSizePerformKey), isTrue);
      });
    });

    testWidgets(
      'a tap outside the panel is absorbed and dismisses the overlay',
      (tester) async {
        // The overlay installs a full-screen barrier so taps behind it can't
        // reach the card/navigation; an outside tap closes it (a modal panel).
        await _pumpPerform(
          tester,
          dance: _dance(
            figures: [_chain()],
            walkthrough: 'A1: neighbours balance and swing.',
          ),
        );
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
        final barrier = find.descendant(
          of: find.byType(PerformWalkthroughOverlay),
          matching: find.byType(ModalBarrier),
        );
        expect(barrier, findsOneWidget);

        // Tapping the barrier (the area outside the bottom panel) dismisses the
        // overlay, proving it absorbs taps that would otherwise reach the card
        // / edge navigation behind it.
        await tester.tap(barrier, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(PerformWalkthroughOverlay), findsNothing);
      },
    );
  });

  group('arrow and Page keys scroll a long card (PLAT-10)', () {
    Dance longDance({String walkthrough = ''}) => _dance(
      figures: [for (var i = 0; i < 40; i++) _chain()],
      walkthrough: walkthrough,
    );

    ScrollPosition scrollOf(WidgetTester tester, Type within) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(within),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    Future<void> pumpLong(WidgetTester tester, {String walkthrough = ''}) =>
        _pumpPerform(
          tester,
          dance: longDance(walkthrough: walkthrough),
          surfaceSize: const Size(1000, 800),
        );

    for (final keys in [
      (LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp),
      (LogicalKeyboardKey.pageDown, LogicalKeyboardKey.pageUp),
    ]) {
      testWidgets('${keys.$1.keyLabel} scrolls on and ${keys.$2.keyLabel} '
          'back, and both stop at the ends', (tester) async {
        await pumpLong(tester);
        final position = scrollOf(tester, PerformCard);
        expect(position.maxScrollExtent, greaterThan(0));
        expect(position.pixels, 0);

        await tester.sendKeyEvent(keys.$1);
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(0));

        var presses = 0;
        while (position.pixels < position.maxScrollExtent) {
          await tester.sendKeyEvent(keys.$1);
          await tester.pumpAndSettle();
          expect(++presses, lessThan(50));
        }
        // At the end another press changes nothing and does not throw.
        await tester.sendKeyEvent(keys.$1);
        await tester.pumpAndSettle();
        expect(position.pixels, position.maxScrollExtent);

        while (position.pixels > 0) {
          await tester.sendKeyEvent(keys.$2);
          await tester.pumpAndSettle();
          expect(++presses, lessThan(100));
        }
        expect(position.pixels, 0);
        expect(find.byType(PerformDanceScreen), findsOneWidget);
      });
    }

    testWidgets('opening the walkthrough from the keyboard leaves the keys '
        'working', (tester) async {
      await pumpLong(tester, walkthrough: List.filled(80, 'Line.').join('\n'));
      final toggle = find.byKey(const ValueKey('perform-walkthrough-toggle'));
      // Tab to the toggle, as a keyboard user would.
      for (var i = 0; i < 20; i++) {
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused?.findAncestorWidgetOfExactType<IconButton>()?.key ==
            toggle.evaluate().single.widget.key) {
          break;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
      final overlay = scrollOf(tester, PerformWalkthroughOverlay);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      expect(overlay.pixels, greaterThan(0));
    });

    testWidgets('with the walkthrough open the keys scroll it, not the card', (
      tester,
    ) async {
      await pumpLong(tester, walkthrough: List.filled(80, 'Line.').join('\n'));
      await tester.tap(
        find.byKey(const ValueKey('perform-walkthrough-toggle')),
      );
      await tester.pumpAndSettle();
      final overlay = scrollOf(tester, PerformWalkthroughOverlay);
      final card = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(PerformCard),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(overlay.maxScrollExtent, greaterThan(0));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(overlay.pixels, greaterThan(0));
      expect(card.pixels, 0);
    });
  });
}
