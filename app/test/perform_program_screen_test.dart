import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph, SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/colour_dance_theme_scope.dart';
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/perform_text_scale.dart';
import 'package:compendium_app/src/screens/perform_card.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/screens/perform_walkthrough_overlay.dart';
import 'package:compendium_app/src/screens/program_summary_screen.dart';
import 'package:compendium_app/src/screens/settings_screen.dart'
    show
        kAutoSizePerformKey,
        kPerformCanonicalViewKey,
        kPerformStageModeKey,
        kPerformTextScaleKey,
        kShowProgramSlotCallerNotesKey;
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/theme/wcag.dart';

import 'support/test_repositories.dart';
import 'support/fake_wakelock.dart';
import 'support/l10n_harness.dart';

final _now = DateTime.utc(2026, 1, 1);
final _renderer = FigureRenderer(contraTaxonomy);

Dance _dance({
  required String id,
  required String title,
  String walkthrough = '',
  List<String> authorIds = const [],
}) => Dance(
  id: id,
  title: title,
  authorIds: authorIds,
  figures: [
    Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
  ],
  status: DanceStatus.active,
  walkthrough: walkthrough,
  createdAt: _now,
  updatedAt: _now,
);

ProgramSlot _slot({
  required String id,
  required int position,
  String? danceId,
  String? text,
  bool isAlt = false,
  int? walkthroughMinutes,
  int? danceMinutes,
  bool? isPurgedDance = false,
}) => ProgramSlot(
  id: id,
  position: position,
  danceId: danceId,
  text: text,
  isPurgedDance: isPurgedDance,
  isAlt: isAlt,
  walkthroughMinutes: walkthroughMinutes,
  danceMinutes: danceMinutes,
);

Program _program(List<ProgramSlot> slots, {String title = 'Spring Dance'}) =>
    Program(
      id: 'p1',
      title: title,
      slots: slots,
      createdAt: _now,
      updatedAt: _now,
    );

/// Loads a [CollectionData] backed by the given dances so slots resolve to
/// real [Dance]s the way the program editor does.
/// [synced] names dances written as sync writes them, keeping their bytes: a
/// save upgrades a contra figure in an English dance to its English twin
/// (ADR-010 §4.6).
Future<CollectionData> _dataWith(
  List<Dance> dances, {
  Set<String> synced = const {},
  CompendiumRepositories? repositories,
}) async {
  final repos = repositories ?? openTestRepositories();
  for (final d in dances) {
    if (synced.contains(d.id)) {
      await repos.dances.writeFromSync(d);
    } else {
      await repos.dances.create(d);
    }
  }
  return CollectionData.load(repos);
}

Future<void> _pumpProgram(
  WidgetTester tester, {
  required Program program,
  required CollectionData data,
  int initialGroup = 0,
  Dialect? activeDialect,
  bool autoSize = false,
  bool colourThemes = false,
  bool? stageMode,
  double? textScale,
  double? systemTextScale,
  bool showProgramSlotCallerNotes = true,
  Size surfaceSize = const Size(1400, 2400),
  bool settle = true,
  DialectLibraryController? dialectLibrary,
  DialectLibraries? dialectLibraries,
  CompendiumRepositories? repositories,
  Map<String, Dance> danceOverrides = const {},
  Map<String, String> authorNameOverrides = const {},
  int? initialWalkthroughEndedAtSlotSeconds,
  String? initialWalkthroughEndedSlotId,
  Locale? locale,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(activeDialect ?? Dialect.larksRobins);
  addTearDown(notifier.dispose);
  final byForm = ValueNotifier(
    dialectLibraries?.active ?? DialectsByForm.defaults,
  );
  void syncDialects() => byForm.value = dialectLibraries!.active;
  dialectLibraries?.addListener(syncDialects);
  addTearDown(() {
    dialectLibraries?.removeListener(syncDialects);
    byForm.dispose();
  });
  final repos = repositories ?? openTestRepositories();
  await repos.settings.set(kAutoSizePerformKey, autoSize);
  if (stageMode != null) {
    await repos.settings.set(kPerformStageModeKey, stageMode);
  }
  final colourNotifier = ValueNotifier<bool>(colourThemes);
  addTearDown(colourNotifier.dispose);
  final themeNotifier = ValueNotifier<AppThemeSelection>(
    AppThemeSelection.system,
  );
  addTearDown(themeNotifier.dispose);
  if (textScale != null) {
    await repos.settings.set(kPerformTextScaleKey, textScale);
  }
  await repos.settings.set(
    kShowProgramSlotCallerNotesKey,
    showProgramSlotCallerNotes,
  );
  Widget withLibrary(Widget child) =>
      dialectLibraries == null && dialectLibrary == null
      ? child
      : DialectLibraryScope(
          libraries:
              dialectLibraries ?? DialectLibraries.withContra(dialectLibrary!),
          child: child,
        );
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: systemTextScale == null
                ? null
                : TextScaler.linear(systemTextScale),
          ),
          child: ColourDanceThemeScope(
            notifier: colourNotifier,
            child: AppThemeScope(
              notifier: themeNotifier,
              child: withLibrary(
                dialectLibraries == null
                    ? ActiveDialectScope(notifier: notifier, child: child!)
                    : ActiveDialectScope.byForm(
                        dialects: byForm,
                        child: child!,
                      ),
              ),
            ),
          ),
        ),
      ),
      home: PerformProgramScreen(
        program: program,
        data: data,
        renderer: _renderer,
        danceOverrides: danceOverrides,
        authorNameOverrides: authorNameOverrides,
        initialGroup: initialGroup,
        initialWalkthroughEndedAtSlotSeconds:
            initialWalkthroughEndedAtSlotSeconds,
        initialWalkthroughEndedSlotId: initialWalkthroughEndedSlotId,
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Reads the current text of a keyed [Text] widget (e.g. the running clock or
/// per-slot elapsed readout), which live inside an [ExcludeSemantics] wrapper
/// but are still present in the widget tree.
String _textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

/// Parses a `MM:SS` / `H:MM:SS` readout back into whole seconds.
int _seconds(String display) {
  final parts = display.split(':').map(int.parse).toList();
  return parts.length == 3
      ? parts[0] * 3600 + parts[1] * 60 + parts[2]
      : parts[0] * 60 + parts[1];
}

/// Mirrors the screen's `H:MM:SS` / `MM:SS` formatting for assertions.
String _fmt(int totalSeconds) {
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  final minutes = (totalSeconds ~/ 60) % 60;
  final hours = totalSeconds ~/ 3600;
  return hours > 0
      ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds'
      : '$minutes:$seconds';
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('perform resolves dances from fresh editor overrides', (
    tester,
  ) async {
    final data = await _dataWith(const []);
    final dance = _dance(id: 'fresh', title: 'Fresh Dance');

    await _pumpProgram(
      tester,
      program: _program([_slot(id: 's1', position: 0, danceId: dance.id)]),
      data: data,
      danceOverrides: {dance.id: dance},
    );

    expect(find.text('Fresh Dance'), findsOneWidget);
  });

  testWidgets('perform resolves fresh author names with dance overrides', (
    tester,
  ) async {
    final data = await _dataWith(const []);
    final dance = _dance(
      id: 'fresh',
      title: 'Fresh Dance',
      authorIds: const ['author-1'],
    );

    await _pumpProgram(
      tester,
      program: _program([_slot(id: 's1', position: 0, danceId: dance.id)]),
      data: data,
      danceOverrides: {dance.id: dance},
      authorNameOverrides: const {'author-1': 'Fresh Choreographer'},
    );

    expect(find.text('Fresh Choreographer'), findsOneWidget);
  });

  testWidgets('perform names the interpreters, with the years', (tester) async {
    final data = await _dataWith(const []);
    final dance =
        _dance(
          id: 'fresh',
          title: 'Fresh Dance',
          authorIds: const ['author-1'],
        ).copyWith(
          composedOn: PartialDate(1651),
          interpreterIds: const ['interp-1'],
          interpretedOn: PartialDate(1916),
        );

    await _pumpProgram(
      tester,
      program: _program([_slot(id: 's1', position: 0, danceId: dance.id)]),
      data: data,
      danceOverrides: {dance.id: dance},
      authorNameOverrides: const {
        'author-1': 'John Playford',
        'interp-1': 'Cecil Sharp',
      },
    );

    expect(find.text('John Playford (1651)'), findsOneWidget);
    expect(find.text('Interpreted by Cecil Sharp (1916)'), findsOneWidget);
  });

  setUp(installFakeWakelock);

  testWidgets('unreadable figures warn only on their program slot', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const warning = "These figures can't be read.";
    final unreadable = Dance(
      id: 'unreadable',
      title: 'Unreadable fixture',
      figuresSource: const UnreadableFigures('[{"synthetic":'),
      callingNotes: 'Usable calling cue',
      status: DanceStatus.active,
      createdAt: _now,
      updatedAt: _now,
    );
    final readable = _dance(id: 'readable', title: 'Readable fixture');
    final data = await _dataWith(
      [readable, unreadable],
      synced: {unreadable.id},
    );
    final program = _program([
      _slot(id: 's0', position: 0, danceId: readable.id),
      _slot(
        id: 's1',
        position: 1,
        danceId: unreadable.id,
        text: 'Usable slot cue',
      ),
      _slot(id: 's2', position: 2, danceId: readable.id),
      _slot(id: 's3', position: 3, text: 'Plain announcement'),
      _slot(id: 's4', position: 4, text: 'Break'),
    ]);
    await _pumpProgram(tester, program: program, data: data, autoSize: true);
    expect(find.text(warning), findsNothing);
    expect(find.bySemanticsLabel(warning), findsNothing);

    await tester.tap(find.byKey(const ValueKey('perform-next')));
    await tester.pumpAndSettle();
    expect(find.text(warning), findsOneWidget);
    expect(find.bySemanticsLabel(warning), findsOneWidget);
    expect(find.text('No figures yet.'), findsNothing);
    expect(find.text('Usable calling cue'), findsOneWidget);
    expect(find.textContaining('Usable slot cue'), findsOneWidget);
    final warningText = tester.widget<Text>(find.text(warning));
    final warningTheme = Theme.of(tester.element(find.text(warning)));
    expect(warningTheme.brightness, Brightness.dark);
    expect(
      Wcag.meetsAA(
        warningText.style!.color!,
        warningTheme.scaffoldBackgroundColor,
      ),
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('perform-timer-pause')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    for (final title in ['Readable fixture', 'Plain announcement', 'Break']) {
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pumpAndSettle();
      expect(find.text(title), findsWidgets);
      expect(find.text(warning), findsNothing);
      expect(find.bySemanticsLabel(warning), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    }
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('perform-prev')));
      await tester.pumpAndSettle();
    }
    expect(find.text(warning), findsOneWidget);
    expect(find.bySemanticsLabel(warning), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('next/prev moves between groups', (tester) async {
    final data = await _dataWith([
      _dance(id: 'd1', title: 'First Dance'),
      _dance(id: 'd2', title: 'Second Dance'),
    ]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2'),
      ]),
    );

    expect(find.text('First Dance'), findsOneWidget);
    expect(find.text('Slot 1 of 2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('perform-next')));
    await tester.pumpAndSettle();
    expect(find.text('Second Dance'), findsOneWidget);
    expect(find.text('Slot 2 of 2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('perform-prev')));
    await tester.pumpAndSettle();
    expect(find.text('First Dance'), findsOneWidget);
  });

  testWidgets('program Perform shows per-slot caller notes above the title', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'Noted Dance')]);
    await _pumpProgram(
      tester,
      program: _program([
        _slot(
          id: 's1',
          position: 0,
          danceId: 'd1',
          text: 'Call this one gently',
        ),
      ]),
      data: data,
    );

    expect(find.text('Caller note: Call this one gently'), findsOneWidget);
    expect(
      tester
          .getTopLeft(find.byKey(const ValueKey('perform-slot-caller-note')))
          .dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('perform-title'))).dy,
      ),
    );
  });

  testWidgets(
    'notes-only and empty dances in a program: notes first, Next still works',
    (tester) async {
      final data = await _dataWith([
        _dance(
          id: 'd1',
          title: 'Notes Only',
        ).copyWith(figures: const [], callingNotes: 'Teach by ear'),
        _dance(id: 'd2', title: 'Empty Dance').copyWith(figures: const []),
        _dance(id: 'd3', title: 'Last Dance'),
      ]);
      await _pumpProgram(
        tester,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1'),
          _slot(id: 's2', position: 1, danceId: 'd2'),
          _slot(id: 's3', position: 2, danceId: 'd3'),
        ]),
        data: data,
      );

      expect(find.text('Notes Only'), findsOneWidget);
      expect(
        tester.getRect(find.text('Calling notes')).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('No figures yet.')).top),
      );

      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pumpAndSettle();
      expect(find.text('Empty Dance'), findsOneWidget);
      expect(find.text('No figures yet.'), findsOneWidget);
      expect(find.text('Calling notes'), findsNothing);
      expect(find.byKey(const ValueKey('perform-timer-pause')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pumpAndSettle();
      expect(find.text('Last Dance'), findsOneWidget);
    },
  );

  testWidgets('the card pointer opens the one walkthrough overlay', (
    tester,
  ) async {
    final data = await _dataWith([
      _dance(
        id: 'd1',
        title: 'Prose Dance',
      ).copyWith(figures: const [], walkthrough: 'Slow circle left'),
    ]);
    await _pumpProgram(
      tester,
      program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
      data: data,
    );
    expect(find.byType(PerformWalkthroughOverlay), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(PerformCard),
        matching: find.text('Show walkthrough'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
    expect(find.text('Slow circle left'), findsOneWidget);
    // The band's toggle is the same state: it closes what the pointer opened.
    await tester.tap(find.byKey(const ValueKey('perform-walkthrough-toggle')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformWalkthroughOverlay), findsNothing);
  });

  testWidgets(
    'arrow keys still move on after the card button opened the overlay',
    (tester) async {
      final data = await _dataWith([
        _dance(
          id: 'd1',
          title: 'Prose Dance',
        ).copyWith(figures: const [], walkthrough: 'Slow circle left'),
        _dance(id: 'd2', title: 'Next Dance'),
      ]);
      await _pumpProgram(
        tester,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1'),
          _slot(id: 's2', position: 1, danceId: 'd2'),
        ]),
        data: data,
      );
      await tester.tap(
        find.byKey(const ValueKey('perform-card-show-walkthrough')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
      // The pointer button keeps its place, disabled, while the overlay is open.
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey('perform-card-show-walkthrough')),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(
        find.byKey(const ValueKey('perform-walkthrough-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('Next Dance'), findsOneWidget);
    },
  );

  testWidgets('the same dance twice shows each slot its own note', (
    tester,
  ) async {
    final data = await _dataWith([
      _dance(
        id: 'd1',
        title: 'Twice',
      ).copyWith(figures: const [], callingNotes: 'Teach by ear'),
    ]);
    await _pumpProgram(
      tester,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1', text: 'First time'),
        _slot(id: 's2', position: 1, danceId: 'd1', text: 'Second time'),
      ]),
      data: data,
    );
    expect(find.text('Caller note: First time'), findsOneWidget);
    expect(find.text('Caller note: Second time'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('perform-next')));
    await tester.pumpAndSettle();
    expect(find.text('Caller note: Second time'), findsOneWidget);
    expect(find.text('Caller note: First time'), findsNothing);
    expect(find.text('Teach by ear'), findsOneWidget);
  });

  testWidgets('program Perform canonicalizes caller notes by default', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'Noted Dance')]);
    await _pumpProgram(
      tester,
      program: _program([
        _slot(
          id: 's1',
          position: 0,
          danceId: 'd1',
          text: 'Gypsy with the gents',
        ),
      ]),
      data: data,
    );

    expect(
      find.text('Caller note: Shoulder round with the larks'),
      findsOneWidget,
    );
  });

  testWidgets('a larks/robins-only dance keeps the active dialect in its '
      'slot caller note', (tester) async {
    // No author recorded: the title alone says the dance requires larks and
    // robins (`requiresLarksRobins`).
    final data = await _dataWith([_dance(id: 'd1', title: 'Renewed Joy')]);
    await _pumpProgram(
      tester,
      program: _program([
        _slot(
          id: 's1',
          position: 0,
          danceId: 'd1',
          text: 'Gypsy with the gents',
        ),
      ]),
      data: data,
      activeDialect: Dialect.leadsFollows,
    );

    // The dance's figures take larks and robins; the slot's note is the
    // program's, so it stays in the reader's Leads/Follows.
    expect(find.textContaining('robins'), findsWidgets);
    expect(find.textContaining('follows'), findsNothing);
    expect(
      find.text('Caller note: Shoulder round with the leads'),
      findsOneWidget,
    );
  });

  testWidgets('program Perform hides per-slot caller notes when disabled', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'Noted Dance')]);
    await _pumpProgram(
      tester,
      showProgramSlotCallerNotes: false,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1', text: 'Hidden note'),
      ]),
      data: data,
    );

    expect(find.textContaining('Hidden note'), findsNothing);
    expect(
      find.byKey(const ValueKey('perform-slot-caller-note')),
      findsNothing,
    );
  });

  testWidgets(
    'program Perform does not flash caller notes while loading a disabled setting',
    (tester) async {
      final data = await _dataWith([_dance(id: 'd1', title: 'Noted Dance')]);
      await _pumpProgram(
        tester,
        showProgramSlotCallerNotes: false,
        settle: false,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1', text: 'Hidden note'),
        ]),
        data: data,
      );

      expect(find.textContaining('Hidden note'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.textContaining('Hidden note'), findsNothing);
    },
  );

  testWidgets('program Perform omits whitespace-only caller notes', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'Noted Dance')]);
    await _pumpProgram(
      tester,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1', text: '   \n\t'),
      ]),
      data: data,
    );

    expect(
      find.byKey(const ValueKey('perform-slot-caller-note')),
      findsNothing,
    );
    expect(find.textContaining('Caller note:'), findsNothing);
  });

  group('AppBar responsive overflow (issue #433)', () {
    // The full Perform toolbar is ~10 controls; on phones narrower than ~430px
    // it used to RenderFlex-overflow, clipping the stage-mode toggle. Secondary
    // actions now collapse into a "More actions" overflow while the stage toggle
    // (and the per-gig dialect quick-switch) stay inline. These tests mount the
    // FULL action set — DialectLibraryScope so the quick-switch renders and a
    // group with alternates so alt-swap shows — so the no-overflow assertions
    // are meaningful.

    Future<DialectLibraryController> loadedLibrary() async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      final controller = DialectLibraryController(repos.settings);
      await controller.load();
      addTearDown(controller.dispose);
      return controller;
    }

    Future<void> pumpFullSet(WidgetTester tester, Size size) async {
      final data = await _dataWith([
        _dance(id: 'd1', title: 'Primary Dance'),
        _dance(id: 'd2', title: 'Alternate Dance'),
      ]);
      await _pumpProgram(
        tester,
        data: data,
        // Primary + alt collapse into one navigable group, so `hasAlternates`
        // is true and the swap control is part of the action set.
        program: _program([
          // s1 (the current slot) carries a non-null planned length so the
          // timing readout renders its LONGER "planned N min" form — the widest
          // content the FittedBox scale-down is there to protect at 360–430px.
          // Without it the readout is short and the scale-down path (and thus
          // this regression guard) would never be exercised (issue #433).
          //
          // It also carries a walkthrough so the dance-start toggle (issue
          // #1659) is part of the bar being measured; without one the button
          // never renders and this guard could not notice it overflowing.
          _slot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            walkthroughMinutes: 10,
            danceMinutes: 45,
          ),
          _slot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
        ]),
        surfaceSize: size,
        dialectLibrary: await loadedLibrary(),
      );
    }

    const inlineSecondaryKeys = [
      'perform-adjust',
      'perform-jump',
      'perform-metronome',
      'perform-alt-swap',
      'decrease-text-size',
      'increase-text-size',
      'perform-autosize-toggle',
    ];
    const overflowItemKeys = [
      'perform-adjust-menu',
      'perform-jump-menu',
      'perform-metronome-menu',
      'perform-alt-swap-menu',
      'decrease-text-size-menu',
      'increase-text-size-menu',
      'perform-autosize-toggle-menu',
    ];

    for (final width in const [360.0, 430.0]) {
      testWidgets(
        'collapses secondary actions with no overflow at ${width.toInt()}px',
        (tester) async {
          await pumpFullSet(tester, Size(width, 900));

          // No RenderFlex overflow (or any other exception) during layout.
          expect(tester.takeException(), isNull);

          // The current slot renders the longer "planned N min" readout that the
          // FittedBox scale-down protects; assert it's actually present so this
          // setup can't silently regress to the short readout and let a future
          // overflow slip through unnoticed.
          expect(find.byKey(const ValueKey('perform-planned')), findsOneWidget);

          // The dance-start toggle (issue #1659) is present and keeps its full
          // 44px target: it lives outside both FittedBoxes, so the readout's
          // scale-down cannot shrink it.
          expect(
            // getRect (not getSize) so a FittedBox paint transform would show.
            tester
                .getRect(find.byKey(const ValueKey('perform-dance-start')))
                .size,
            const Size(44, 44),
          );

          // Primary actions stay inline and reachable.
          expect(
            find.byKey(const ValueKey('perform-stage-toggle')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('dialect-quick-switch')),
            findsOneWidget,
          );
          // The overflow control is present...
          expect(
            find.byKey(const ValueKey('perform-overflow-menu')),
            findsOneWidget,
          );
          // ...and secondary actions are NOT inline (they moved to overflow).
          for (final key in inlineSecondaryKeys) {
            expect(
              find.byKey(ValueKey(key)),
              findsNothing,
              reason: '$key should be collapsed into the overflow menu',
            );
          }

          // Opening the overflow menu makes every secondary action reachable.
          await tester.tap(find.byKey(const ValueKey('perform-overflow-menu')));
          await tester.pumpAndSettle();
          for (final key in overflowItemKeys) {
            expect(
              find.byKey(ValueKey(key)),
              findsOneWidget,
              reason: '$key should be reachable via the overflow menu',
            );
          }
          expect(
            find.byKey(const ValueKey('perform-dialect-toggle-menu')),
            findsNothing,
            reason:
                'canonical wording is a dialect-switch choice, not a toggle',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('a secondary action in the overflow menu stays functional', (
      tester,
    ) async {
      await pumpFullSet(tester, const Size(360, 900));

      await tester.tap(find.byKey(const ValueKey('perform-overflow-menu')));
      await tester.pumpAndSettle();
      // "Jump to slot" opens the jump sheet just as the inline button did.
      await tester.tap(find.byKey(const ValueKey('perform-jump-menu')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('perform-jump-list')), findsOneWidget);
    });

    testWidgets('stage-mode toggle stays inline and works on a narrow phone', (
      tester,
    ) async {
      await pumpFullSet(tester, const Size(360, 900));

      // Stage mode defaults on (high-contrast scheme).
      expect(
        Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
        AppColorSchemes.highContrast,
      );
      // The inline toggle (not the overflow menu) flips it — no menu needed.
      await tester.tap(find.byKey(const ValueKey('perform-stage-toggle')));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
        isNot(AppColorSchemes.highContrast),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the full action set inline on a wide tablet', (
      tester,
    ) async {
      await pumpFullSet(tester, const Size(1024, 1366));

      expect(tester.takeException(), isNull);
      // No overflow control on wide layouts.
      expect(find.byKey(const ValueKey('perform-overflow-menu')), findsNothing);
      // Every action renders inline.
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

  testWidgets('keyboard arrows navigate between groups', (tester) async {
    final data = await _dataWith([
      _dance(id: 'd1', title: 'First Dance'),
      _dance(id: 'd2', title: 'Second Dance'),
    ]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2'),
      ]),
    );

    expect(find.text('First Dance'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Second Dance'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.text('First Dance'), findsOneWidget);

    // Page keys work too.
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(find.text('Second Dance'), findsOneWidget);
  });

  group('vertical keys read a long card before changing slot (PLAT-10)', () {
    Dance longDance(String id, String title) => Dance(
      id: id,
      title: title,
      figures: [
        for (var i = 0; i < 40; i++)
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 8}),
      ],
      status: DanceStatus.active,
      createdAt: _now,
      updatedAt: _now,
    );

    ScrollPosition cardScroll(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(PerformCard),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    String position(WidgetTester tester) => _textOf(tester, 'perform-position');

    Future<void> pumpLong(WidgetTester tester) async {
      final data = await _dataWith([
        longDance('d1', 'First Dance'),
        longDance('d2', 'Second Dance'),
      ]);
      await _pumpProgram(
        tester,
        data: data,
        surfaceSize: const Size(1000, 800),
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1'),
          _slot(id: 's2', position: 1, danceId: 'd2'),
        ]),
      );
    }

    for (final key in [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.pageDown,
    ]) {
      testWidgets('${key.keyLabel} scrolls to the end, then moves on', (
        tester,
      ) async {
        await pumpLong(tester);
        final start = position(tester);
        expect(cardScroll(tester).maxScrollExtent, greaterThan(0));

        var presses = 0;
        while (cardScroll(tester).pixels < cardScroll(tester).maxScrollExtent) {
          final before = cardScroll(tester).pixels;
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(position(tester), start, reason: 'still reading slot 1');
          expect(cardScroll(tester).pixels, greaterThan(before));
          expect(++presses, lessThan(50));
        }

        // The end is showing: the next press turns the page, and the new slot
        // opens at its top.
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(position(tester), isNot(start));
        expect(find.text('Second Dance'), findsOneWidget);
        expect(cardScroll(tester).pixels, 0);
      });
    }

    testWidgets('auto-size: a card too long to fit still scrolls first', (
      tester,
    ) async {
      final huge = Dance(
        id: 'd1',
        title: 'First Dance',
        figures: [
          for (var i = 0; i < 200; i++)
            Figure(move: 'chain', params: {'who': 'role2s', 'beats': 8}),
        ],
        status: DanceStatus.active,
        createdAt: _now,
        updatedAt: _now,
      );
      final data = await _dataWith([huge, _dance(id: 'd2', title: 'Second')]);
      await _pumpProgram(
        tester,
        data: data,
        autoSize: true,
        surfaceSize: const Size(1000, 800),
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1'),
          _slot(id: 's2', position: 1, danceId: 'd2'),
        ]),
      );
      final start = position(tester);
      expect(cardScroll(tester).maxScrollExtent, greaterThan(0));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(position(tester), start);
      expect(cardScroll(tester).pixels, greaterThan(0));
    });

    testWidgets('Up scrolls back to the top before going back', (tester) async {
      await pumpLong(tester);
      final first = position(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      final second = position(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(cardScroll(tester).pixels, greaterThan(0));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(position(tester), second);
      expect(cardScroll(tester).pixels, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(position(tester), first);
      expect(cardScroll(tester).pixels, 0);
    });

    testWidgets('Left and Right change slot however far the card scrolled', (
      tester,
    ) async {
      await pumpLong(tester);
      final first = position(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(cardScroll(tester).pixels, greaterThan(0));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(position(tester), isNot(first));
      expect(cardScroll(tester).pixels, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(position(tester), first);
      expect(cardScroll(tester).pixels, 0);
    });
  });

  testWidgets('jump-to-slot jumps to a chosen slot', (tester) async {
    final data = await _dataWith([
      _dance(id: 'd1', title: 'First Dance'),
      _dance(id: 'd2', title: 'Second Dance'),
      _dance(id: 'd3', title: 'Third Dance'),
    ]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2'),
        _slot(id: 's3', position: 2, danceId: 'd3'),
      ]),
    );

    await tester.tap(find.byKey(const ValueKey('perform-jump')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('perform-jump-slot-2')));
    await tester.pumpAndSettle();

    expect(find.text('Third Dance'), findsOneWidget);
    expect(find.text('Slot 3 of 3'), findsOneWidget);
  });

  testWidgets('ALT swap changes the shown dance within a group', (
    tester,
  ) async {
    final data = await _dataWith([
      _dance(id: 'd1', title: 'Primary Dance'),
      _dance(id: 'd2', title: 'Alternate Dance'),
    ]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
      ]),
    );

    // Primary + its alt collapse into a single navigable group.
    expect(find.text('Slot 1 of 1'), findsOneWidget);
    expect(find.text('Primary Dance'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('perform-alt-swap')));
    await tester.pumpAndSettle();

    expect(find.text('Alternate Dance'), findsOneWidget);
    // Still one navigable position — swapping does not advance — and the
    // position line names the alternate showing (#3084).
    expect(find.text('Slot 1 of 1 · alternate 1 of 1'), findsOneWidget);
  });

  testWidgets('free-text-only slot renders as a text card (no figures)', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'A Dance')]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([_slot(id: 's1', position: 0, text: 'Waltz break')]),
    );

    expect(find.byKey(const ValueKey('perform-text')), findsOneWidget);
    expect(find.text('Waltz break'), findsOneWidget);
    // No dance header/figures on a text-only slot.
    expect(find.byKey(const ValueKey('perform-title')), findsNothing);
    expect(find.byType(PerformCard), findsNothing);
    // No alternates here, so the swap control is hidden.
    expect(find.byKey(const ValueKey('perform-alt-swap')), findsNothing);
  });

  testWidgets(
    'unresolved dance-linked caller notes use the display preference',
    (tester) async {
      final data = await _dataWith(const []);
      final program = _program([
        _slot(
          id: 's1',
          position: 0,
          danceId: 'missing-dance',
          text: 'Gypsy with the gents',
          isPurgedDance: null,
        ),
      ]);
      await _pumpProgram(tester, data: data, program: program);

      // The card headlines "Dance unavailable"; the converted note is only a
      // secondary line (PRF-02 — it used to be the whole card).
      final card = tester.widget<PerformTextCard>(find.byType(PerformTextCard));
      expect(card.text, startsWith('Dance unavailable'));
      expect(
        find.textContaining('Shoulder round with the larks'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'unresolved dance-linked slot hides the note when notes are off',
    (tester) async {
      final data = await _dataWith(const []);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(
            id: 's1',
            position: 0,
            danceId: 'missing-dance',
            text: 'Gypsy with the gents',
            isPurgedDance: null,
          ),
        ]),
        showProgramSlotCallerNotes: false,
      );

      expect(find.text('Dance unavailable'), findsOneWidget);
      expect(find.textContaining('Shoulder round'), findsNothing);
    },
  );

  testWidgets(
    'a soft-deleted slot dance still shows its figures and is marked deleted',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Gone Dance'));
      await repos.dances.softDelete('d1', at: _now);
      final data = await CollectionData.load(repos);
      final program = _program([
        _slot(
          id: 's1',
          position: 0,
          danceId: 'd1',
          text: 'Remember to teach the shoulder round slowly',
        ),
      ]);
      expect(data.dancesById.containsKey('d1'), isFalse);
      await _pumpProgram(
        tester,
        data: data,
        program: program,
        danceOverrides: (await resolveDeletedSlotDances(
          repos.dances,
          repos.choreographers,
          program.slots,
          data,
        )).dances,
      );

      expect(find.byType(PerformCard), findsOneWidget);
      expect(find.byKey(const ValueKey('perform-text')), findsNothing);
      // The card itself carries the deleted marker and the dance's figures.
      expect(find.text('Gone Dance (deleted dance)'), findsOneWidget);
      expect(find.text('robins chain'), findsOneWidget);
      expect(find.text('Untitled slot'), findsNothing);
      expect(find.text('Dance unavailable'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('perform-jump')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('perform-jump-list')),
          matching: find.text('Gone Dance (deleted dance)'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('a break reads as the translated label, not the stored token', (
    tester,
  ) async {
    final data = await _dataWith(const []);
    await _pumpProgram(
      tester,
      data: data,
      locale: const Locale('de'),
      program: _program([
        _slot(id: 's1', position: 0, text: 'First'),
        _slot(id: 's2', position: 1, text: 'Break'),
      ]),
    );

    await tester.tap(find.byKey(const ValueKey('perform-jump')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('perform-jump-slot-1')),
        matching: find.text('Pause'),
      ),
      findsOneWidget,
    );
    expect(find.text('Break'), findsNothing);
  });

  for (final autoSize in [false, true]) {
    testWidgets('break uses manual scale with auto-size $autoSize', (
      tester,
    ) async {
      final data = await _dataWith(const []);
      await _pumpProgram(
        tester,
        data: data,
        locale: const Locale('de'),
        autoSize: autoSize,
        textScale: 2,
        systemTextScale: 1.5,
        program: _program([
          _slot(id: 's1', position: 0, text: '  BREAK  '),
          _slot(id: 's2', position: 1, text: 'Waltz break'),
        ]),
      );

      final card = find.byKey(const ValueKey(('perform-card', 's1')));
      final icon = find.descendant(
        of: card,
        matching: find.byIcon(Icons.free_breakfast_outlined),
      );
      final label = find.descendant(of: card, matching: find.text('Pause'));
      expect(icon, findsOneWidget);
      expect(label, findsOneWidget);
      expect(MediaQuery.textScalerOf(tester.element(label)).scale(1), 3);
      final iconSize = tester.widget<Icon>(icon).size!;
      final bodySize = Theme.of(
        tester.element(label),
      ).textTheme.bodyLarge!.fontSize!;
      expect(tester.widget<Text>(label).style?.fontSize, bodySize);
      expect(iconSize, closeTo(bodySize * 2 * 3, 0.01));
      expect(tester.getCenter(icon).dx, closeTo(tester.getCenter(card).dx, 1));
      expect(tester.getCenter(label).dx, closeTo(tester.getCenter(card).dx, 1));
      expect(
        tester.getBottomLeft(icon).dy,
        lessThan(tester.getTopLeft(label).dy),
      );

      await tester.tap(find.byKey(const ValueKey('increase-text-size')));
      await tester.pumpAndSettle();
      expect(
        MediaQuery.textScalerOf(tester.element(label)).scale(1),
        closeTo(3.3, 0.001),
      );
      expect(
        tester.widget<Icon>(icon).size!,
        closeTo(bodySize * 2 * 3.3, 0.01),
      );

      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pumpAndSettle();
      expect(find.text('Waltz break'), findsOneWidget);
      expect(find.byType(PerformTextCard), findsOneWidget);
    });
  }

  testWidgets('a purged dance named Break remains a text card', (tester) async {
    final data = await _dataWith(const []);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([
        _slot(id: 's1', position: 0, text: 'Break', isPurgedDance: true),
      ]),
    );
    expect(find.byType(PerformTextCard), findsOneWidget);
    expect(find.byType(PerformBreakCard), findsNothing);
  });

  testWidgets(
    'the jump sheet numbers dances only: a break takes no number (GIG-10)',
    (tester) async {
      final data = await _dataWith(const []);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(id: 's1', position: 0, text: 'First'),
          _slot(id: 's2', position: 1, text: 'Break'),
          _slot(id: 's3', position: 2, text: 'Second'),
        ]),
      );

      await tester.tap(find.byKey(const ValueKey('perform-jump')));
      await tester.pumpAndSettle();

      String? numberOf(int index) {
        final avatar = find.descendant(
          of: find.byKey(ValueKey('perform-jump-slot-$index')),
          matching: find.byType(CircleAvatar),
        );
        final text = find.descendant(of: avatar, matching: find.byType(Text));
        return text.evaluate().isEmpty ? null : tester.widget<Text>(text).data;
      }

      expect([numberOf(0), numberOf(1), numberOf(2)], ['1', null, '2']);
    },
  );

  testWidgets(
    'an unresolvable slot dance shows Dance unavailable, not Untitled slot',
    (tester) async {
      final data = await _dataWith(const []);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([_slot(id: 's1', position: 0, danceId: 'gone')]),
      );

      expect(find.text('Dance unavailable'), findsOneWidget);
      expect(find.text('Untitled slot'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('perform-jump')));
      await tester.pumpAndSettle();
      expect(find.text('Dance unavailable'), findsNWidgets(2));
      expect(find.text('Untitled slot'), findsNothing);
    },
  );

  test(
    'resolveDeletedSlotDances includes deleted, skips live and missing',
    () async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'live', title: 'Live Dance'));
      await repos.dances.create(_dance(id: 'dead', title: 'Dead Dance'));
      await repos.dances.softDelete('dead', at: _now);
      final data = await CollectionData.load(repos);
      final program = _program([
        _slot(id: 's1', position: 0, danceId: 'live'),
        _slot(id: 's2', position: 1, danceId: 'dead'),
        _slot(id: 's3', position: 2, danceId: 'dead', isAlt: true),
        _slot(id: 's4', position: 3, danceId: 'purged'),
        _slot(id: 's5', position: 4, text: 'Break'),
      ]);

      final resolved = (await resolveDeletedSlotDances(
        repos.dances,
        repos.choreographers,
        program.slots,
        data,
      )).dances;

      expect(resolved.keys, ['dead']);
      expect(resolved['dead']!.isDeleted, isTrue);
    },
  );

  test(
    "resolveDeletedSlotDances names a deleted dance's deleted interpreter",
    () async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'i1', name: 'Cecil Sharp'),
      );
      await repos.dances.create(
        _dance(
          id: 'dead',
          title: 'Dead Dance',
        ).copyWith(interpreterIds: const ['i1']),
      );
      await repos.dances.softDelete('dead', at: _now);
      await repos.choreographers.delete('i1', at: _now);
      final data = await CollectionData.load(repos);
      expect(data.choreographerNames.containsKey('i1'), isFalse);

      final resolved = await resolveDeletedSlotDances(
        repos.dances,
        repos.choreographers,
        _program([_slot(id: 's1', position: 0, danceId: 'dead')]).slots,
        data,
      );

      expect(resolved.authorNames, {'i1': 'Cecil Sharp'});
    },
  );

  testWidgets('entry from the program summary opens the program Perform view', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Summary Dance'));
    await repos.programs.create(
      _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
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
        home: const ProgramSummaryScreen(programId: 'p1'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();

    expect(find.byType(PerformProgramScreen), findsOneWidget);
    expect(find.text('Summary Dance'), findsOneWidget);
  });

  testWidgets('exit control returns to the summary', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Summary Dance'));
    await repos.programs.create(
      _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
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
        home: const ProgramSummaryScreen(programId: 'p1'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsOneWidget);

    // Exit is guarded (#434): the close control asks to confirm first.
    await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
    await tester.pumpAndSettle();

    expect(find.byType(PerformProgramScreen), findsNothing);
    expect(find.byType(ProgramSummaryScreen), findsOneWidget);
  });

  testWidgets('a stray single tap on the exit control does not leave Perform', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Summary Dance'));
    await repos.dances.create(_dance(id: 'd2', title: 'Second Dance'));
    await repos.programs.create(
      _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2'),
      ]),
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
        home: const ProgramSummaryScreen(programId: 'p1'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsOneWidget);

    // A single tap surfaces the confirmation instead of dropping out.
    await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsOneWidget);
    expect(find.byType(PerformProgramScreen), findsOneWidget);

    // Choosing "Keep performing" dismisses the guard and stays in Perform.
    await tester.tap(find.byKey(const ValueKey('perform-exit-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsNothing);
    expect(find.byType(PerformProgramScreen), findsOneWidget);
  });

  testWidgets('rapid double-tap on the exit control shows only one dialog', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Summary Dance'));
    await repos.programs.create(
      _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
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
        home: const ProgramSummaryScreen(programId: 'p1'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsOneWidget);

    // Two rapid taps, before the first dialog has finished animating in
    // (issue #666, parity with #612): the re-entrancy guard must ensure only
    // one confirmation dialog is ever stacked.
    await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
    await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsOneWidget);

    // Confirming pops exactly one screen — back to the summary, not past it
    // into some other route a stacked second dialog might reach.
    await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsNothing);
    expect(find.byType(ProgramSummaryScreen), findsOneWidget);
  });

  testWidgets('re-entry resumes at the last slot with the clock preserved', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
    await repos.dances.create(_dance(id: 'd2', title: 'Second Dance'));
    await repos.dances.create(_dance(id: 'd3', title: 'Third Dance'));
    await repos.programs.create(
      _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2'),
        _slot(id: 's3', position: 2, danceId: 'd3'),
      ]),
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
        home: const ProgramSummaryScreen(programId: 'p1'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsOneWidget);

    // Advance to slot 2 and let the program clock run.
    await tester.tap(find.byKey(const ValueKey('perform-next')));
    await tester.pump();
    expect(_textOf(tester, 'perform-position'), 'Slot 2 of 3');
    await tester.pump(const Duration(seconds: 7));
    final clockBefore = _seconds(_textOf(tester, 'perform-clock'));
    expect(clockBefore, greaterThanOrEqualTo(7));

    // Guarded exit back to the summary.
    await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsNothing);

    // Re-enter: back at slot 2 with the clock preserved, not reset to slot 1.
    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsOneWidget);
    expect(_textOf(tester, 'perform-position'), 'Slot 2 of 3');
    expect(
      _seconds(_textOf(tester, 'perform-clock')),
      greaterThanOrEqualTo(clockBefore),
    );
  });

  testWidgets(
    're-entry preserves the per-slot timer and a paused (frozen) session',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await repos.dances.create(_dance(id: 'd2', title: 'Second Dance'));
      await repos.programs.create(
        _program([
          _slot(id: 's1', position: 0, danceId: 'd1'),
          _slot(id: 's2', position: 1, danceId: 'd2'),
        ]),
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
          home: const ProgramSummaryScreen(programId: 'p1'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();

      // Move to slot 2 so the resumed group is not the default slot 1, accrue
      // per-slot time, then pause so the whole session is frozen on exit.
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pump();
      expect(_textOf(tester, 'perform-position'), 'Slot 2 of 2');
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(find.byKey(const ValueKey('perform-timer-pause')));
      await tester.pump();

      final slotBefore = _textOf(tester, 'perform-slot-elapsed');
      final clockBefore = _textOf(tester, 'perform-clock');
      expect(_seconds(slotBefore), greaterThanOrEqualTo(6));
      // Paused reflected in the toggle state before we leave.
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('perform-timer-pause')),
            )
            .isSelected,
        isTrue,
      );

      // Guarded exit and re-entry.
      await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsOneWidget);

      // The per-slot timer resumes where it was (slotStartSeconds preserved),
      // not reset to 0:00, and the session is still paused.
      expect(_textOf(tester, 'perform-position'), 'Slot 2 of 2');
      expect(_textOf(tester, 'perform-slot-elapsed'), slotBefore);
      expect(_textOf(tester, 'perform-clock'), clockBefore);
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('perform-timer-pause')),
            )
            .isSelected,
        isTrue,
      );

      // Still frozen after re-entry: advancing time changes nothing.
      await tester.pump(const Duration(seconds: 5));
      expect(_textOf(tester, 'perform-slot-elapsed'), slotBefore);
      expect(_textOf(tester, 'perform-clock'), clockBefore);
    },
  );

  testWidgets('opens in the dark-stage high-contrast theme by default', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
    );

    final scheme = Theme.of(
      tester.element(find.byType(PerformCard)),
    ).colorScheme;
    expect(scheme, AppColorSchemes.highContrast);
    expect(scheme.brightness, Brightness.dark);
    expect(scheme.surface, AppColorSchemes.highContrast.surface);
  });

  testWidgets('position label resolves under the stage theme when on', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
    );

    // The BottomAppBar position label must read its text style from a context
    // below PerformStageTheme, so on the dark stage BottomAppBar it uses the
    // stage theme's on-surface color rather than the ambient (light) theme.
    final positionContext = tester.element(
      find.byKey(const ValueKey('perform-position')),
    );
    expect(Theme.of(positionContext).colorScheme, AppColorSchemes.highContrast);
  });

  testWidgets('stage toggle falls back to the ambient theme and back', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
    );

    expect(
      Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
      AppColorSchemes.highContrast,
    );

    await tester.tap(find.byKey(const ValueKey('perform-stage-toggle')));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
      isNot(AppColorSchemes.highContrast),
    );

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
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
    );

    final toggle = find.byKey(const ValueKey('perform-stage-toggle'));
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

  testWidgets('new Perform controls are keyboard- and AT-reachable', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final data = await _dataWith([
      _dance(id: 'd1', title: 'Primary Dance'),
      _dance(id: 'd2', title: 'Alternate Dance'),
      _dance(id: 'd3', title: 'Third Dance'),
    ]);
    // Open at the middle group so both prev and next are enabled, and give the
    // first group an alternate so the swap control is present.
    await _pumpProgram(
      tester,
      data: data,
      initialGroup: 1,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
        _slot(id: 's3', position: 2, danceId: 'd3'),
      ]),
    );

    // The middle group (index 1) has no alternates, so swap is hidden there.
    // Navigate back to the first group, which does carry an alternate.
    await tester.tap(find.byKey(const ValueKey('perform-prev')));
    await tester.pumpAndSettle();

    for (final (key, label) in const [
      ('perform-program-exit', 'Exit Perform mode'),
      ('perform-jump', 'Jump to slot'),
      ('perform-alt-swap', 'Show alternate'),
      ('perform-next', 'Next slot'),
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

    // Prev is enabled once we are on the last group again.
    await tester.tap(find.byKey(const ValueKey('perform-next')));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byKey(const ValueKey('perform-prev'))),
      isSemantics(
        tooltip: 'Previous slot',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
      ),
    );

    handle.dispose();
  });

  testWidgets('the running program clock advances with wall time', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
    );

    final baseline = _seconds(_textOf(tester, 'perform-clock'));

    await tester.pump(const Duration(seconds: 65));
    expect(_textOf(tester, 'perform-clock'), _fmt(baseline + 65));

    // Past an hour it switches to the H:MM:SS form.
    await tester.pump(const Duration(seconds: 3600));
    final past = _textOf(tester, 'perform-clock');
    expect(past, _fmt(baseline + 3665));
    expect(past.split(':').length, 3);
  });

  testWidgets('per-slot elapsed advances and resets on navigation', (
    tester,
  ) async {
    final data = await _dataWith([
      _dance(id: 'd1', title: 'First Dance'),
      _dance(id: 'd2', title: 'Second Dance'),
      _dance(id: 'd3', title: 'Third Dance'),
    ]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2'),
        _slot(id: 's3', position: 2, danceId: 'd3'),
      ]),
    );

    // Next resets the per-slot timer (to an exact zero) but keeps the program
    // clock running.
    await tester.tap(find.byKey(const ValueKey('perform-next')));
    await tester.pump();
    expect(_textOf(tester, 'perform-slot-elapsed'), '0:00');

    final clockAfterReset = _seconds(_textOf(tester, 'perform-clock'));
    await tester.pump(const Duration(seconds: 2));
    expect(_textOf(tester, 'perform-slot-elapsed'), '0:02');
    expect(_seconds(_textOf(tester, 'perform-clock')), clockAfterReset + 2);

    // Prev also resets.
    await tester.tap(find.byKey(const ValueKey('perform-prev')));
    await tester.pump();
    expect(_textOf(tester, 'perform-slot-elapsed'), '0:00');

    await tester.pump(const Duration(seconds: 3));
    expect(_textOf(tester, 'perform-slot-elapsed'), '0:03');

    // Jump resets. (pumpAndSettle advances the clock slightly after the reset,
    // so assert the per-slot timer dropped rather than an exact zero.)
    await tester.tap(find.byKey(const ValueKey('perform-jump')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('perform-jump-slot-2')));
    await tester.pumpAndSettle();
    expect(_seconds(_textOf(tester, 'perform-slot-elapsed')), lessThan(3));
  });

  testWidgets('alt-swap resets the per-slot elapsed', (tester) async {
    final data = await _dataWith([
      _dance(id: 'd1', title: 'Primary Dance'),
      _dance(id: 'd2', title: 'Alternate Dance'),
    ]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
      ]),
    );

    await tester.pump(const Duration(seconds: 5));
    expect(
      _seconds(_textOf(tester, 'perform-slot-elapsed')),
      greaterThanOrEqualTo(5),
    );
    final clockBefore = _seconds(_textOf(tester, 'perform-clock'));

    await tester.tap(find.byKey(const ValueKey('perform-alt-swap')));
    await tester.pump();
    expect(_textOf(tester, 'perform-slot-elapsed'), '0:00');
    // Program clock keeps running across the swap.
    expect(_seconds(_textOf(tester, 'perform-clock')), clockBefore);
  });

  testWidgets(
    'split planned minutes render when present and are absent when null',
    (tester) async {
      final data = await _dataWith([
        _dance(id: 'd1', title: 'Timed Dance'),
        _dance(id: 'd2', title: 'Untimed Dance'),
      ]);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            walkthroughMinutes: 3,
            danceMinutes: 5,
          ),
          _slot(id: 's2', position: 1, danceId: 'd2'),
        ]),
      );

      expect(find.byKey(const ValueKey('perform-planned')), findsOneWidget);
      expect(
        find.text('planned 8 min (3 walkthrough + 5 dance)'),
        findsOneWidget,
      );
      // Fix-B item 7: "(3:5)" read as a clock beside the m:ss clocks. The
      // split must hold no `a:b` pair, which is what the clocks look like.
      final planned = tester.widget<Text>(
        find.byKey(const ValueKey('perform-planned')),
      );
      expect(planned.data, isNot(matches(RegExp(r'\d+:\d+'))));

      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('perform-planned')), findsNothing);
    },
  );

  testWidgets(
    'walkthrough and final over-run cues use their split thresholds',
    (tester) async {
      final data = await _dataWith([_dance(id: 'd1', title: 'Timed Dance')]);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            walkthroughMinutes: 1,
            danceMinutes: 1,
          ),
        ]),
      );

      expect(find.byKey(const ValueKey('perform-over')), findsNothing);
      expect(
        find.byKey(const ValueKey('perform-walkthrough-complete')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 60));
      expect(
        find.byKey(const ValueKey('perform-walkthrough-complete')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('perform-over')), findsNothing);
      // The walkthrough cue appears after its threshold, but the dance's final
      // over-run cue waits for the combined walkthrough + dance duration.
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byKey(const ValueKey('perform-walkthrough-complete')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('perform-over')), findsNothing);
      await tester.pump(const Duration(seconds: 59));
      expect(find.byKey(const ValueKey('perform-over')), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('perform-over')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('perform-walkthrough-complete')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'walkthrough cue stays absent when walkthrough minutes are unset',
    (tester) async {
      final data = await _dataWith([_dance(id: 'd1', title: 'Timed Dance')]);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1', danceMinutes: 1),
        ]),
      );

      await tester.pump(const Duration(seconds: 2));
      expect(
        find.byKey(const ValueKey('perform-walkthrough-complete')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 61));
      expect(
        find.byKey(const ValueKey('perform-walkthrough-complete')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('perform-over')), findsOneWidget);
    },
  );

  testWidgets(
    'walkthrough cue stays absent when walkthrough minutes are zero',
    (tester) async {
      final data = await _dataWith([_dance(id: 'd1', title: 'Timed Dance')]);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            walkthroughMinutes: 0,
            danceMinutes: 1,
          ),
        ]),
      );

      await tester.pump(const Duration(seconds: 2));
      expect(
        find.byKey(const ValueKey('perform-walkthrough-complete')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 61));
      expect(
        find.byKey(const ValueKey('perform-walkthrough-complete')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('perform-over')), findsOneWidget);
    },
  );

  testWidgets('pause stops the timers and resume continues them', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
    );

    final start = _seconds(_textOf(tester, 'perform-clock'));
    await tester.pump(const Duration(seconds: 2));
    expect(_seconds(_textOf(tester, 'perform-clock')), start + 2);

    await tester.tap(find.byKey(const ValueKey('perform-timer-pause')));
    await tester.pump();
    final frozenClock = _textOf(tester, 'perform-clock');
    final frozenSlot = _textOf(tester, 'perform-slot-elapsed');
    await tester.pump(const Duration(seconds: 5));
    // Frozen while paused.
    expect(_textOf(tester, 'perform-clock'), frozenClock);
    expect(_textOf(tester, 'perform-slot-elapsed'), frozenSlot);

    await tester.tap(find.byKey(const ValueKey('perform-timer-pause')));
    await tester.pump();
    final resumed = _seconds(_textOf(tester, 'perform-clock'));
    await tester.pump(const Duration(seconds: 3));
    expect(_seconds(_textOf(tester, 'perform-clock')), resumed + 3);
  });

  testWidgets('pause/resume toggle is keyboard/AT-reachable with state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      data: data,
      program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
    );

    final pause = find.byKey(const ValueKey('perform-timer-pause'));
    expect(
      tester.getSemantics(pause),
      isSemantics(
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasToggledState: true,
        isToggled: false,
      ),
      reason: 'pause toggle starts in the running (un-paused) state',
    );

    await tester.tap(pause);
    await tester.pump();
    expect(
      tester.getSemantics(pause),
      isSemantics(
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasToggledState: true,
        isToggled: true,
      ),
      reason: 'pause toggle announces its paused state after tapping',
    );

    handle.dispose();
  });

  testWidgets(
    'a per-second tick rebuilds only the clock, not the card/figures',
    (tester) async {
      final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
      );

      // Capture the exact PerformCard widget instance and the clock reading.
      final cardBefore = tester.widget<PerformCard>(find.byType(PerformCard));
      final clockBefore = _seconds(_textOf(tester, 'perform-clock'));

      await tester.pump(const Duration(seconds: 1));

      // The clock advanced (the tick fired)...
      expect(_seconds(_textOf(tester, 'perform-clock')), clockBefore + 1);
      // ...but the screen did not rebuild: the card is the same widget
      // instance, so `deriveSections`/`renderSummary` are not re-run each
      // second (that full-rebuild storm was the bug).
      final cardAfter = tester.widget<PerformCard>(find.byType(PerformCard));
      expect(identical(cardBefore, cardAfter), isTrue);
    },
  );

  group('auto-size (ROADMAP G.1)', () {
    testWidgets('prewarmed cards stay visible throughout colour transitions', (
      tester,
    ) async {
      final data = await _dataWith([
        _dance(id: 'red', title: 'Red Dance'),
        _dance(id: 'blue', title: 'Blue Dance'),
      ]);
      await _pumpProgram(
        tester,
        data: data,
        autoSize: true,
        colourThemes: true,
        stageMode: false,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'red'),
          _slot(id: 's2', position: 1, danceId: 'blue'),
          _slot(id: 's3', position: 2, text: 'Green Announcement'),
        ]),
      );
      final firstColour = Theme.of(
        tester.element(find.byKey(const ValueKey('perform-title'))),
      ).textTheme.headlineSmall!.color;
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pump();
      final title = find.byKey(const ValueKey('perform-title'));
      final opacity = find.ancestor(of: title, matching: find.byType(Opacity));
      final scale = MediaQuery.textScalerOf(tester.element(title)).scale(1);
      for (var frame = 0; frame < 20; frame++) {
        expect(tester.widget<Opacity>(opacity.first).opacity, 1);
        expect(MediaQuery.textScalerOf(tester.element(title)).scale(1), scale);
        await tester.pump(const Duration(milliseconds: 16));
      }
      final lastColour = Theme.of(
        tester.element(title),
      ).textTheme.headlineSmall!.color;
      expect(lastColour, isNot(firstColour));
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pump();
      final text = find.byKey(const ValueKey('perform-text'));
      final textOpacity = find.ancestor(
        of: text,
        matching: find.byType(Opacity),
      );
      final textScale = MediaQuery.textScalerOf(tester.element(text)).scale(1);
      for (var frame = 0; frame < 20; frame++) {
        expect(tester.widget<Opacity>(textOpacity.first).opacity, 1);
        expect(
          MediaQuery.textScalerOf(tester.element(text)).scale(1),
          textScale,
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
    });

    testWidgets(
      'prewarm skips structural breaks without blocking later cards',
      (tester) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'After Break')]);
        await _pumpProgram(
          tester,
          data: data,
          autoSize: true,
          program: _program([
            _slot(id: 'break', position: 0, text: 'Break'),
            _slot(id: 'dance', position: 1, danceId: 'd1'),
          ]),
        );
        await tester.tap(find.byKey(const ValueKey('increase-text-size')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('perform-next')));
        await tester.pump();
        final card = tester.widget<PerformCard>(find.byType(PerformCard));
        expect(card.autoSize, isTrue);
        final title = find.byKey(const ValueKey('perform-title'));
        final opacity = find.ancestor(
          of: title,
          matching: find.byType(Opacity),
        );
        expect(tester.widget<Opacity>(opacity.first).opacity, 1);
      },
    );

    testWidgets('adjustments follow a dance, not other dances or preferences', (
      tester,
    ) async {
      final data = await _dataWith([
        _dance(id: 'd1', title: 'First Dance'),
        _dance(id: 'd2', title: 'Second Dance'),
      ]);
      final program = _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(
          id: 'alt',
          position: 1,
          danceId: 'd1',
          isAlt: true,
          text: 'Different caller note',
        ),
        _slot(id: 's2', position: 2, danceId: 'd2'),
        _slot(id: 's3', position: 3, text: 'Water break'),
        _slot(id: 's4', position: 4, danceId: 'd1'),
      ]);
      await _pumpProgram(tester, program: program, data: data, autoSize: true);
      double scale(String key) => MediaQuery.textScalerOf(
        tester.element(find.byKey(ValueKey(key))),
      ).scale(1);
      Future<void> tap(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      final fitA = scale('perform-title');
      await tap('increase-text-size');
      expect(scale('perform-title'), closeTo(fitA + kPerformScaleStep, 0.001));
      await tap('perform-alt-swap');
      expect(scale('perform-title'), closeTo(fitA + kPerformScaleStep, 0.001));
      await tap('perform-next');
      expect(
        tester.widget<PerformCard>(find.byType(PerformCard)).scaleOverride,
        isNull,
      );
      expect(
        tester.widget<PerformCard>(find.byType(PerformCard)).autoSize,
        isTrue,
      );
      final fitB = scale('perform-title');
      await tap('perform-next');
      final textFit = scale('perform-text');
      await tap('decrease-text-size');
      expect(
        scale('perform-text'),
        closeTo(textFit - kPerformScaleStep, 0.001),
      );
      await tap('perform-next');
      expect(scale('perform-title'), closeTo(fitA + kPerformScaleStep, 0.001));
      await tap('perform-prev');
      expect(
        scale('perform-text'),
        closeTo(textFit - kPerformScaleStep, 0.001),
      );
      await tap('perform-prev');
      expect(scale('perform-title'), fitB);
      final repos = RepositoriesScope.of(
        tester.element(find.byType(PerformProgramScreen)),
      );
      expect(await repos.settings.get(kPerformTextScaleKey), isNull);
      expect(await repos.settings.get(kAutoSizePerformKey), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpProgram(tester, program: program, data: data, autoSize: true);
      expect(scale('perform-title'), fitA);
    });

    testWidgets(
      'prewarms unvisited dance and text slots before first display',
      (tester) async {
        final data = await _dataWith([
          _dance(id: 'd1', title: 'First Dance'),
          _dance(id: 'd2', title: 'Second Dance'),
        ]);
        await _pumpProgram(
          tester,
          data: data,
          autoSize: true,
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1'),
            _slot(id: 's2', position: 1, danceId: 'd2'),
            _slot(id: 's3', position: 2, text: 'Water break'),
          ]),
        );
        for (final key in ['perform-title', 'perform-text']) {
          await tester.tap(find.byKey(const ValueKey('perform-next')));
          await tester.pump();
          final content = find.byKey(ValueKey(key));
          final opacity = find.ancestor(
            of: content,
            matching: find.byType(Opacity),
          );
          expect(tester.widget<Opacity>(opacity.first).opacity, 1);
          final initial = MediaQuery.textScalerOf(
            tester.element(content),
          ).scale(1);
          for (var frame = 0; frame < 20; frame++) {
            await tester.pump();
            expect(
              MediaQuery.textScalerOf(tester.element(content)).scale(1),
              initial,
            );
            expect(tester.widget<Opacity>(opacity.first).opacity, 1);
          }
        }
      },
    );

    testWidgets(
      'prewarm is bounded and safely disposes while still preparing',
      (tester) async {
        await _pumpProgram(
          tester,
          data: await _dataWith([]),
          autoSize: true,
          settle: false,
          program: _program([
            for (var i = 0; i < 200; i++)
              _slot(id: 's$i', position: i, text: 'Announcement $i'),
          ]),
        );
        expect(
          find.byType(PerformTextCard, skipOffstage: false).evaluate().length,
          lessThanOrEqualTo(2),
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    for (final change in ['viewport', 'system text']) {
      testWidgets('prewarm restarts for $change changes', (tester) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
        await _pumpProgram(
          tester,
          data: data,
          autoSize: true,
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1'),
            _slot(
              id: 's2',
              position: 1,
              text: 'An announcement with several words',
            ),
          ]),
        );
        if (change == 'viewport') {
          await tester.binding.setSurfaceSize(const Size(1024, 900));
        } else {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('perform-next')));
        await tester.pump();
        final text = find.byKey(const ValueKey('perform-text'));
        final opacity = find.ancestor(of: text, matching: find.byType(Opacity));
        expect(tester.widget<Opacity>(opacity.first).opacity, 1);
        final scale = MediaQuery.textScalerOf(tester.element(text)).scale(1);
        await tester.pumpAndSettle();
        expect(MediaQuery.textScalerOf(tester.element(text)).scale(1), scale);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('recomputes the fit when navigating to another slot', (
      tester,
    ) async {
      final data = await _dataWith([
        _dance(id: 'd1', title: 'Short'),
        _dance(id: 'd2', title: 'Short'),
      ]);
      final program = _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's2', position: 1, text: 'Break — grab water and rest up'),
      ]);

      await _pumpProgram(tester, program: program, data: data, autoSize: true);

      // First slot is a dance card; auto-size settled without overflow.
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('perform-title')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pumpAndSettle();

      // Second slot is a text-only card; the fit recomputes cleanly.
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('perform-text')), findsOneWidget);
    });

    testWidgets(
      'recomputes the fit for the same dance with a different caller note',
      (tester) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'Short')]);
        const longNote =
            'Call the transition slowly, then repeat the ending phrase twice '
            'before moving on to the next figure. Keep the timing steady and '
            'give the dancers room to breathe before starting the final '
            'sequence.';
        await _pumpProgram(
          tester,
          data: data,
          autoSize: true,
          surfaceSize: const Size(500, 450),
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1', text: 'Brief note'),
            _slot(id: 's2', position: 1, danceId: 'd1', text: longNote),
          ]),
        );

        final shortTitleHeight = tester
            .getSize(find.byKey(const ValueKey('perform-title')))
            .height;
        await tester.tap(find.byKey(const ValueKey('perform-next')));
        await tester.pumpAndSettle();
        expect(find.text('Caller note: $longNote'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byKey(const ValueKey('perform-title'))).height,
          lessThan(shortTitleHeight),
        );

        await tester.tap(find.byKey(const ValueKey('perform-prev')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('perform-next')));
        await tester.pumpAndSettle();
        expect(find.text('Caller note: $longNote'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'revisiting a fitted slot keeps its scale (no auto-size grow-in flash)',
      (tester) async {
        final data = await _dataWith([
          _dance(id: 'd1', title: 'First Dance'),
          _dance(id: 'd2', title: 'Second Dance'),
        ]);
        await _pumpProgram(
          tester,
          data: data,
          autoSize: true,
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1'),
            _slot(id: 's2', position: 1, danceId: 'd2'),
          ]),
        );

        // Slot 1 has settled at its fitted scale.
        final fitted = tester.getSize(
          find.byKey(const ValueKey('perform-title')),
        );

        // Visit slot 2 (settles at its own fit), then return to slot 1.
        await tester.tap(find.byKey(const ValueKey('perform-next')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('perform-prev')));
        // Exactly one frame after returning: the cached per-slot scale means
        // slot 1 renders at its remembered fit immediately. Without the cache
        // the fit restarts at minScale, so the title would be visibly smaller
        // for this frame (the "grow-in" flash) before growing back.
        await tester.pump();

        final revisitFirstFrame = tester.getSize(
          find.byKey(const ValueKey('perform-title')),
        );
        expect(revisitFirstFrame.height, closeTo(fitted.height, 1.0));
      },
    );

    testWidgets(
      'revisiting a dance across a free-text slot keeps its scale (mixed '
      'program)',
      (tester) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
        await _pumpProgram(
          tester,
          data: data,
          autoSize: true,
          // Mixed program: a dance card then a free-text card. Navigating
          // between them swaps card types, which disposes the dance card's
          // `_FitToHeight` state — so only a cache held above that switch keeps
          // the dance's fitted scale for the return visit.
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1'),
            _slot(id: 's2', position: 1, text: 'Break — grab water and rest'),
          ]),
        );

        // Dance slot settled at its fitted scale.
        final fitted = tester.getSize(
          find.byKey(const ValueKey('perform-title')),
        );

        // Go to the free-text slot (a different card type replaces the dance
        // subtree), then back to the dance.
        await tester.tap(find.byKey(const ValueKey('perform-next')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('perform-text')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('perform-prev')));
        // One frame after returning: the parent-owned scale cache means the
        // dance renders at its remembered fit immediately — no grow-in flash,
        // even though its own fit state was disposed while on the text slot.
        await tester.pump();

        final revisitFirstFrame = tester.getSize(
          find.byKey(const ValueKey('perform-title')),
        );
        expect(revisitFirstFrame.height, closeTo(fitted.height, 1.0));
      },
    );

    testWidgets('auto-size toggle is AT-reachable and reflects its state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final data = await _dataWith([_dance(id: 'd1', title: 'Short')]);
      final program = _program([_slot(id: 's1', position: 0, danceId: 'd1')]);

      await _pumpProgram(tester, program: program, data: data, autoSize: true);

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
      );

      // Using A- hands control back to manual sizing.
      await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(toggle), isSemantics(isToggled: false));

      handle.dispose();
    });
  });

  group('a11y prefs persistence (issue #449)', () {
    // Builds the program Perform view against a caller-supplied repositories so
    // a test can seed the settings store (restore) or read it back after
    // interacting (write-through). Mirrors [_pumpProgram] but shares one store.
    Future<void> pumpWith(
      WidgetTester tester,
      CompendiumRepositories repos, {
      required Program program,
      required CollectionData data,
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
          home: PerformProgramScreen(
            program: program,
            data: data,
            renderer: _renderer,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<CollectionData> singleDanceData() =>
        _dataWith([_dance(id: 'd1', title: 'First Dance')]);

    Program singleDanceProgram() =>
        _program([_slot(id: 's1', position: 0, danceId: 'd1')]);

    testWidgets('restores persisted stage mode on entry, and ignores a '
        'canonical view saved by an older version', (tester) async {
      final data = await singleDanceData();
      final repos = openTestRepositories();
      await repos.settings.set(kAutoSizePerformKey, false);
      await repos.settings.set(kPerformStageModeKey, false);
      // Older versions had a "Show canonical terms" toggle and persisted it.
      // With the toggle gone, honoring it would strand the caller in
      // canonical wording with no control to leave it.
      await repos.settings.set(kPerformCanonicalViewKey, true);

      await pumpWith(tester, repos, program: singleDanceProgram(), data: data);

      // Stage mode restored OFF -> the ambient (non-stage) theme applies.
      expect(
        Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
        isNot(AppColorSchemes.highContrast),
      );
      // The dialect's wording, not canonical tokens.
      expect(find.text('robins chain'), findsOneWidget);
      expect(find.text('role2s chain'), findsNothing);
    });

    testWidgets('offers no separate canonical-terms toggle', (tester) async {
      final data = await singleDanceData();
      final repos = openTestRepositories();
      await repos.settings.set(kAutoSizePerformKey, false);

      await pumpWith(tester, repos, program: singleDanceProgram(), data: data);

      // Canonical wording is a choice in the dialect quick-switch instead; the
      // narrow-toolbar tests above assert the quick-switch is present.
      expect(
        find.byKey(const ValueKey('perform-dialect-toggle')),
        findsNothing,
      );
    });

    testWidgets('restores a persisted manual text scale on entry', (
      tester,
    ) async {
      final data = await singleDanceData();
      final repos = openTestRepositories();
      await repos.settings.set(kAutoSizePerformKey, false);
      await repos.settings.set(
        kPerformTextScaleKey,
        kPerformDefaultScale + 2 * kPerformScaleStep,
      );

      await pumpWith(tester, repos, program: singleDanceProgram(), data: data);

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
      final data = await singleDanceData();
      final repos = openTestRepositories();

      await pumpWith(tester, repos, program: singleDanceProgram(), data: data);

      expect(tester.takeException(), isNull);
      expect(
        Theme.of(tester.element(find.byType(PerformCard))).colorScheme,
        AppColorSchemes.highContrast,
      );
      expect(find.text('robins chain'), findsOneWidget);
      expect(find.text('role2s chain'), findsNothing);
    });

    testWidgets('writes each pref through to the settings store on change', (
      tester,
    ) async {
      final data = await singleDanceData();
      final repos = openTestRepositories();
      await repos.settings.set(kAutoSizePerformKey, false);

      await pumpWith(tester, repos, program: singleDanceProgram(), data: data);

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
    testWidgets('shows the active dance-slot walkthrough on toggle', (
      tester,
    ) async {
      final dance = _dance(
        id: 'd1',
        title: 'Sarahs Journey',
        walkthrough: 'A1: neighbours balance and swing.',
      );
      final data = await _dataWith([dance]);
      await _pumpProgram(
        tester,
        program: _program([_slot(id: 's1', position: 0, danceId: 'd1')]),
        data: data,
      );

      final toggle = find.byKey(const ValueKey('perform-walkthrough-toggle'));
      expect(toggle, findsOneWidget);
      expect(find.byType(PerformWalkthroughOverlay), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
      expect(find.text('A1: neighbours balance and swing.'), findsOneWidget);
    });

    testWidgets('no toggle for a free-text-only slot', (tester) async {
      final data = await _dataWith(const []);
      await _pumpProgram(
        tester,
        program: _program([_slot(id: 's1', position: 0, text: 'Waltz break')]),
        data: data,
      );
      expect(
        find.byKey(const ValueKey('perform-walkthrough-toggle')),
        findsNothing,
      );
    });

    // F6 (#3117, the maintainer's decisions of 2026-12-18): the footer
    // buttons, the keys and a pedal stay live while the walkthrough is open,
    // change the slot, and close the walkthrough, which then stays closed on
    // the slot it lands on even when that dance has a walkthrough too. A tap
    // on the card, the edge zones included, only closes it.
    group('slot changes close the walkthrough (#3117 F6)', () {
      const shortWalkthrough = 'A1: neighbours balance and swing.';
      final longWalkthrough = List.generate(
        80,
        (i) => 'Line ${i + 1}: neighbours balance and swing.',
      ).join('\n');

      Future<void> pumpThree(WidgetTester tester, {String? first}) async {
        final data = await _dataWith([
          _dance(
            id: 'd1',
            title: 'First Dance',
            walkthrough: first ?? shortWalkthrough,
          ),
          _dance(
            id: 'd2',
            title: 'Second Dance',
            walkthrough: 'B1: partners swing.',
          ),
          _dance(
            id: 'd3',
            title: 'Third Dance',
            walkthrough: 'A2: long lines.',
          ),
        ]);
        await _pumpProgram(
          tester,
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1'),
            _slot(id: 's2', position: 1, danceId: 'd2'),
            _slot(id: 's3', position: 2, danceId: 'd3'),
          ]),
          data: data,
          initialGroup: 1,
        );
        expect(find.text('Slot 2 of 3'), findsOneWidget);
      }

      Future<void> openWalkthrough(WidgetTester tester) async {
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
      }

      void expectClosedOn(String position, String title) {
        expect(find.text(position), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        expect(
          find.byType(PerformWalkthroughOverlay),
          findsNothing,
          reason:
              'the walkthrough closes on a slot change and does not '
              'reopen on the next card that has one',
        );
        expect(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
          findsOneWidget,
          reason:
              'the next dance has a walkthrough, so the overlay could '
              'have reopened there',
        );
      }

      testWidgets('the footer Next and Previous buttons', (tester) async {
        await pumpThree(tester);
        await openWalkthrough(tester);
        await tester.tap(find.byKey(const ValueKey('perform-next')));
        await tester.pumpAndSettle();
        expectClosedOn('Slot 3 of 3', 'Third Dance');

        await openWalkthrough(tester);
        await tester.tap(find.byKey(const ValueKey('perform-prev')));
        await tester.pumpAndSettle();
        expectClosedOn('Slot 2 of 3', 'Second Dance');
      });

      testWidgets('the right and left arrow keys', (tester) async {
        await pumpThree(tester);
        await openWalkthrough(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expectClosedOn('Slot 3 of 3', 'Third Dance');

        await openWalkthrough(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expectClosedOn('Slot 2 of 3', 'Second Dance');
      });

      testWidgets('Page Down and Page Up, as a page-turner pedal sends them', (
        tester,
      ) async {
        await pumpThree(tester);
        await openWalkthrough(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pumpAndSettle();
        expectClosedOn('Slot 3 of 3', 'Third Dance');

        await openWalkthrough(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
        await tester.pumpAndSettle();
        expectClosedOn('Slot 2 of 3', 'Second Dance');

        await openWalkthrough(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expectClosedOn('Slot 3 of 3', 'Third Dance');
      });

      testWidgets('a long walkthrough is read to its end before Page Down '
          'turns the page, as a long card is', (tester) async {
        final data = await _dataWith([
          _dance(id: 'd1', title: 'First Dance', walkthrough: longWalkthrough),
          _dance(
            id: 'd2',
            title: 'Second Dance',
            walkthrough: 'B1: partners swing.',
          ),
        ]);
        await _pumpProgram(
          tester,
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1'),
            _slot(id: 's2', position: 1, danceId: 'd2'),
          ]),
          data: data,
        );
        await openWalkthrough(tester);
        final scroll = tester
            .widget<SingleChildScrollView>(
              find.descendant(
                of: find.byType(PerformWalkthroughOverlay),
                matching: find.byType(SingleChildScrollView),
              ),
            )
            .controller!;

        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pumpAndSettle();
        expect(scroll.offset, greaterThan(0), reason: 'it read on first');
        expect(find.text('Slot 1 of 2'), findsOneWidget);
        expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
        // ↑ reads back a step rather than leaving the slot.
        final afterDown = scroll.offset;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(scroll.offset, lessThan(afterDown));
        expect(find.text('Slot 1 of 2'), findsOneWidget);

        // Bounded, so a walkthrough that never let go fails rather than
        // hangs; far more presses than this text needs.
        for (var press = 0; press < 400; press++) {
          if (find.byType(PerformWalkthroughOverlay).evaluate().isEmpty) {
            break;
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
          await tester.pumpAndSettle();
        }
        expectClosedOn('Slot 2 of 2', 'Second Dance');
      });

      // The maintainer's decision of 2026-12-18, superseding F6's edge taps
      // and their acceptance line (https://github.com/ibanner56/CallersCompendium/issues/3117#issuecomment-7853425501):
      // while the walkthrough is open no tap reaches the Perform layer
      // beneath it. A tap outside
      // the panel, on an edge zone too, only closes it; the keys and a pedal
      // still change slot.
      testWidgets('a tap on an edge zone only closes it', (tester) async {
        await pumpThree(tester);
        for (final edge in ['right', 'left']) {
          await openWalkthrough(tester);
          final area = tester.getRect(find.byType(PerformWalkthroughOverlay));
          // High on the edge: inside the 56 px edge zone, above the
          // bottom-anchored panel.
          await tester.tapAt(
            Offset(
              edge == 'right' ? area.right - 20 : area.left + 20,
              area.top + 40,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(PerformWalkthroughOverlay), findsNothing);
          expect(find.text('Slot 2 of 3'), findsOneWidget, reason: edge);
          expect(find.text('Second Dance'), findsOneWidget, reason: edge);
        }
      });

      testWidgets('a tap on the panel itself, at the edge, reads on', (
        tester,
      ) async {
        await pumpThree(tester);
        await openWalkthrough(tester);
        final panel = tester.getRect(
          find.byKey(const ValueKey('perform-walkthrough-overlay')),
        );
        await tester.tapAt(Offset(panel.right - 20, panel.bottom - 20));
        await tester.pumpAndSettle();
        expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
        expect(find.text('Slot 2 of 3'), findsOneWidget);
      });

      testWidgets('a tap away from the edges closes it and keeps the slot', (
        tester,
      ) async {
        await pumpThree(tester);
        await openWalkthrough(tester);
        final area = tester.getRect(find.byType(PerformWalkthroughOverlay));
        await tester.tapAt(Offset(area.center.dx, area.top + 40));
        await tester.pumpAndSettle();
        expect(find.byType(PerformWalkthroughOverlay), findsNothing);
        expect(find.text('Slot 2 of 3'), findsOneWidget);
      });

      testWidgets('Escape closes it and keeps the slot', (tester) async {
        await pumpThree(tester);
        await openWalkthrough(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(PerformWalkthroughOverlay), findsNothing);
        expect(find.text('Slot 2 of 3'), findsOneWidget);
      });

      testWidgets('opened from the toolbar with the keyboard, the slot keys '
          'still reach it', (tester) async {
        await pumpThree(tester);
        final toggle = find.byKey(const ValueKey('perform-walkthrough-toggle'));
        Focus.of(
          tester.element(
            find.descendant(of: toggle, matching: find.byType(Icon)),
          ),
        ).requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expectClosedOn('Slot 3 of 3', 'Third Dance');
      });

      // The agent's call (#3117): an alternate is another card, so Show
      // alternate closes the walkthrough as the slot changes do.
      testWidgets('Show alternate', (tester) async {
        final data = await _dataWith([
          _dance(id: 'd1', title: 'First Dance', walkthrough: 'A1: swing.'),
          _dance(id: 'd1b', title: 'Backup Dance', walkthrough: 'B1: hey.'),
        ]);
        await _pumpProgram(
          tester,
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1'),
            _slot(id: 's1b', position: 1, danceId: 'd1b', isAlt: true),
          ]),
          data: data,
        );
        await openWalkthrough(tester);
        await tester.tap(find.byKey(const ValueKey('perform-alt-swap')));
        await tester.pumpAndSettle();
        expect(_textOf(tester, 'perform-title'), 'Backup Dance');
        expect(find.byType(PerformWalkthroughOverlay), findsNothing);
      });

      testWidgets('Jump to slot', (tester) async {
        await pumpThree(tester);
        await openWalkthrough(tester);
        await tester.tap(find.byKey(const ValueKey('perform-jump')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('perform-jump-slot-2')));
        await tester.pumpAndSettle();
        expectClosedOn('Slot 3 of 3', 'Third Dance');
      });
    });

    // F7 (#3117): the walkthrough is drawn at the dance's current text size,
    // and A−/A+ while it is open size both.
    group('the walkthrough follows the card text size (#3117 F7)', () {
      const walkthrough = 'A1: neighbours balance and swing.';

      double scaleOf(WidgetTester tester, Finder finder) =>
          MediaQuery.textScalerOf(tester.element(finder)).scale(1);

      Finder walkthroughText() => find.descendant(
        of: find.byType(PerformWalkthroughOverlay),
        matching: find.text(walkthrough),
      );
      final cardTitle = find.byKey(const ValueKey('perform-title'));

      Future<CompendiumRepositories> pumpOne(
        WidgetTester tester, {
        required bool autoSize,
      }) async {
        final repos = openTestRepositories();
        final data = await _dataWith([
          _dance(id: 'd1', title: 'First Dance', walkthrough: walkthrough),
          _dance(id: 'd2', title: 'Second Dance', walkthrough: walkthrough),
        ], repositories: repos);
        await _pumpProgram(
          tester,
          program: _program([
            _slot(id: 's1', position: 0, danceId: 'd1'),
            _slot(id: 's2', position: 1, danceId: 'd2'),
          ]),
          data: data,
          autoSize: autoSize,
          textScale: 1.8,
          repositories: repos,
        );
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
        );
        await tester.pumpAndSettle();
        return repos;
      }

      testWidgets('with auto-size off, at the A−/A+ size, and both change '
          'together', (tester) async {
        await pumpOne(tester, autoSize: false);
        expect(scaleOf(tester, cardTitle), closeTo(1.8, 1e-9));
        expect(scaleOf(tester, walkthroughText()), closeTo(1.8, 1e-9));

        await tester.tap(find.byKey(const ValueKey('increase-text-size')));
        await tester.pumpAndSettle();
        expect(find.byType(PerformWalkthroughOverlay), findsOneWidget);
        expect(scaleOf(tester, cardTitle), closeTo(2.0, 1e-9));
        expect(scaleOf(tester, walkthroughText()), closeTo(2.0, 1e-9));

        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.pumpAndSettle();
        expect(scaleOf(tester, cardTitle), closeTo(1.6, 1e-9));
        expect(scaleOf(tester, walkthroughText()), closeTo(1.6, 1e-9));
      });

      testWidgets('with auto-size on, at the fitted size; an adjustment made '
          'while it is open is undone when it closes, and nothing is '
          'persisted', (tester) async {
        final repos = await pumpOne(tester, autoSize: true);
        final toggle = find.byKey(const ValueKey('perform-autosize-toggle'));
        bool fitting() => tester.widget<IconButton>(toggle).isSelected!;
        final fitted = scaleOf(tester, cardTitle);
        expect(fitting(), isTrue);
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
        expect(fitting(), isTrue, reason: 'auto-size comes back on dismiss');
        expect(scaleOf(tester, cardTitle), closeTo(fitted, 1e-9));

        // Closing by changing slot restores the fit of the dance it was
        // opened on, too.
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('increase-text-size')));
        await tester.pumpAndSettle();
        expect(fitting(), isFalse);
        await tester.tap(find.byKey(const ValueKey('perform-next')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('perform-prev')));
        await tester.pumpAndSettle();
        expect(fitting(), isTrue);
        expect(scaleOf(tester, cardTitle), closeTo(fitted, 1e-9));

        expect(await repos.settings.get(kPerformTextScaleKey), 1.8);
        expect(await repos.settings.get(kAutoSizePerformKey), isTrue);
      });

      testWidgets('auto-size turned back on while it is open is restored '
          'after a later adjustment', (tester) async {
        await pumpOne(tester, autoSize: true);
        final toggle = find.byKey(const ValueKey('perform-autosize-toggle'));
        bool fitting() => tester.widget<IconButton>(toggle).isSelected!;
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-close')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.pumpAndSettle();
        expect(fitting(), isFalse);

        // Opened on an adjusted card, then auto-size turned back on: from
        // there the card is auto-sizing, so a teaching adjustment is undone.
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(fitting(), isTrue);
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

      testWidgets('an adjustment made before opening it is kept', (
        tester,
      ) async {
        await pumpOne(tester, autoSize: true);
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-close')),
        );
        await tester.pumpAndSettle();
        final toggle = find.byKey(const ValueKey('perform-autosize-toggle'));
        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.pumpAndSettle();
        final adjusted = scaleOf(tester, cardTitle);
        expect(tester.widget<IconButton>(toggle).isSelected, isFalse);

        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('decrease-text-size')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('perform-walkthrough-close')),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<IconButton>(toggle).isSelected, isFalse);
        expect(scaleOf(tester, cardTitle), lessThan(adjusted));
      });
    });
  });

  // F8 (#3117): Jump opens the card a slot last showed (exact-card resume,
  // #3084), so its row names that alternate instead of only the planned
  // dance, keeping the planned dance's title and set-list number.
  testWidgets('Jump names the remembered alternate it will open (#3117 F8)', (
    tester,
  ) async {
    final data = await _dataWith([
      _dance(id: 'd1', title: 'Planned Dance'),
      _dance(id: 'd1b', title: 'Backup Dance'),
      _dance(id: 'd2', title: 'Second Dance'),
    ]);
    await _pumpProgram(
      tester,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
        _slot(id: 's1b', position: 1, danceId: 'd1b', isAlt: true),
        _slot(id: 's2', position: 2, danceId: 'd2'),
      ]),
      data: data,
    );
    Finder row(int index) => find.byKey(ValueKey('perform-jump-slot-$index'));
    Future<void> openJump() async {
      await tester.tap(find.byKey(const ValueKey('perform-jump')));
      await tester.pumpAndSettle();
    }

    // Before any alternate is shown, the row reads as it always has.
    await openJump();
    expect(
      find.descendant(of: row(0), matching: find.text('1 alternate')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('perform-alt-swap')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('perform-next')));
    await tester.pumpAndSettle();
    expect(find.text('Second Dance'), findsOneWidget);

    await openJump();
    expect(
      find.descendant(of: row(0), matching: find.text('Planned Dance')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row(0), matching: find.text('1')),
      findsOneWidget,
      reason: 'the planned set-list number stays',
    );
    expect(
      find.descendant(
        of: row(0),
        matching: find.text('Opens alternate 1 of 1: Backup Dance'),
      ),
      findsOneWidget,
    );
    await tester.tap(row(0));
    await tester.pumpAndSettle();
    expect(
      _textOf(tester, 'perform-title'),
      'Backup Dance',
      reason: 'the row names the card it opens',
    );
    expect(find.text('Slot 1 of 2 · alternate 1 of 1'), findsOneWidget);
  });

  // The footer used to show two bare "0:04" readouts, and the
  // program title truncated to "Glen Echo Fr…" on a 390 pt phone.
  testWidgets('the footer labels which clock is the program and which the '
      'slot, and the program title wraps instead of truncating', (
    tester,
  ) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      program: _program([
        _slot(id: 's1', position: 0, danceId: 'd1'),
      ], title: 'Glen Echo Friday'),
      data: data,
      surfaceSize: const Size(390, 844),
    );

    expect(tester.takeException(), isNull);
    expect(_textOf(tester, 'perform-clock-label'), 'Program');
    expect(_textOf(tester, 'perform-slot-elapsed-label'), 'Slot');
    // Each label sits just before its own clock.
    final programLabel = tester.getRect(
      find.byKey(const ValueKey('perform-clock-label')),
    );
    final programClock = tester.getRect(
      find.byKey(const ValueKey('perform-clock')),
    );
    final slotLabel = tester.getRect(
      find.byKey(const ValueKey('perform-slot-elapsed-label')),
    );
    final slotClock = tester.getRect(
      find.byKey(const ValueKey('perform-slot-elapsed')),
    );
    expect(programLabel.right, lessThanOrEqualTo(programClock.left));
    expect(programClock.right, lessThanOrEqualTo(slotLabel.left));
    expect(slotLabel.right, lessThanOrEqualTo(slotClock.left));

    final title = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byKey(const ValueKey('perform-program-title')),
        matching: find.byType(RichText),
      ),
    );
    expect(
      title.didExceedMaxLines,
      isFalse,
      reason: 'the whole title is shown, over two lines if need be',
    );
    // At this width the title needs both lines: it wrapped, rather than
    // ellipsizing on one.
    expect(title.size.height, greaterThan(title.text.style!.fontSize! * 1.5));
    // The toolbar is tall enough for both lines.
    final appBar = tester.getRect(find.byType(AppBar));
    final titleRect = tester.getRect(
      find.byKey(const ValueKey('perform-program-title')),
    );
    expect(appBar.top, lessThanOrEqualTo(titleRect.top));
    expect(appBar.bottom, greaterThanOrEqualTo(titleRect.bottom));
  });

  testWidgets('a long timing line on a narrow phone does not shrink the '
      'slot position above it', (tester) async {
    final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
    await _pumpProgram(
      tester,
      program: _program([
        _slot(
          id: 's1',
          position: 0,
          danceId: 'd1',
          // Planned minutes lengthen the timing line; a zero walkthrough
          // keeps the dance-start button out, so the position has the whole
          // centre of the bar to itself.
          walkthroughMinutes: 0,
          danceMinutes: 8,
        ),
      ]),
      data: data,
      surfaceSize: const Size(360, 800),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('perform-planned')), findsOneWidget);
    final position = find.byKey(const ValueKey('perform-position'));
    // Laid-out height against on-screen height: equal means no FittedBox
    // scaled the position down to make room for the timing line.
    expect(
      tester.getRect(position).height,
      closeTo(tester.getSize(position).height, 0.01),
    );
    // The timing line itself is the one that gives way.
    final clock = find.byKey(const ValueKey('perform-clock'));
    expect(
      tester.getRect(clock).height,
      lessThan(tester.getSize(clock).height),
    );
  });

  group('Perform bottom bar and Undo (CS-36)', () {
    Future<List<Program>> pumpPushed(
      WidgetTester tester, {
      required Program program,
      required CollectionData data,
      Size size = const Size(412, 800),
      double textScale = 1.0,
      Future<bool> Function(Program previous, Program adjusted)?
      restoreIfUnchanged,
    }) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(notifier.dispose);
      final repos = openTestRepositories();
      final changed = <Program>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: RepositoriesScope(
              repositories: repos,
              child: ActiveDialectScope(notifier: notifier, child: child!),
            ),
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const ValueKey('open-perform'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PerformProgramScreen(
                      program: program,
                      data: data,
                      renderer: _renderer,
                      onProgramChanged: (_, p) async {
                        changed.add(p);
                        return null;
                      },
                      restoreIfUnchanged: restoreIfUnchanged,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-perform')));
      await tester.pumpAndSettle();
      return changed;
    }

    /// Adjusts, leaves Perform, and taps the surviving "Program adjusted"
    /// Undo; returns the localizations of the screen underneath.
    Future<AppLocalizations> adjustLeaveAndUndo(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('perform-adjust')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('adjust-mark-performed')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('adjust-done')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsNothing);

      final l10n = AppLocalizations.of(
        tester.element(find.byKey(const ValueKey('open-perform'))),
      );
      await tester.tap(find.text(l10n.commonUndo));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return l10n;
    }

    /// Whether [finder]'s semantics node, or an ancestor, is a live region
    /// (what makes a screen reader announce a SnackBar when it appears).
    bool inLiveRegion(WidgetTester tester, Finder finder) {
      SemanticsNode? node = tester.getSemantics(finder);
      while (node != null) {
        if (node.getSemanticsData().flagsCollection.isLiveRegion) return true;
        node = node.parent;
      }
      return false;
    }

    testWidgets(
      'Undo on "Program adjusted" after leaving Perform hands the owner the '
      'previous and adjusted programs and shows nothing when it restores',
      (tester) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
        final program = _program([_slot(id: 's1', position: 0, danceId: 'd1')]);
        final asked = <(Program, Program)>[];
        final changed = await pumpPushed(
          tester,
          program: program,
          data: data,
          size: const Size(1200, 2000),
          restoreIfUnchanged: (previous, adjusted) async {
            asked.add((previous, adjusted));
            return true;
          },
        );

        final l10n = await adjustLeaveAndUndo(tester);

        // The restore is the owner's one atomic step; the screen does not
        // also write the snapshot through onProgramChanged.
        expect(changed, hasLength(1));
        expect(changed.single, isNot(equals(program)));
        expect(asked, hasLength(1));
        expect(asked.single.$1, equals(program));
        expect(asked.single.$2, same(changed.single));
        expect(find.text(l10n.performUndoNoLongerAvailable), findsNothing);
      },
    );

    testWidgets(
      'Undo on "Program adjusted" after leaving Perform is refused, with an '
      'announced message, when the owner reports the program changed since',
      (tester) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
        final program = _program([_slot(id: 's1', position: 0, danceId: 'd1')]);
        final changed = await pumpPushed(
          tester,
          program: program,
          data: data,
          size: const Size(1200, 2000),
          restoreIfUnchanged: (_, _) async => false,
        );

        final l10n = await adjustLeaveAndUndo(tester);

        expect(changed, hasLength(1), reason: 'the snapshot is not written');
        final message = find.text(l10n.performUndoNoLongerAvailable);
        expect(message, findsOneWidget);
        expect(inLiveRegion(tester, message), isTrue);
      },
    );

    testWidgets(
      'Undo on "Program adjusted" after leaving Perform is refused when the '
      'owner cannot say whether the program changed',
      (tester) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
        final program = _program([_slot(id: 's1', position: 0, danceId: 'd1')]);
        final changed = await pumpPushed(
          tester,
          program: program,
          data: data,
          size: const Size(1200, 2000),
        );

        final l10n = await adjustLeaveAndUndo(tester);

        expect(changed, hasLength(1));
        expect(find.text(l10n.performUndoNoLongerAvailable), findsOneWidget);
      },
    );

    testWidgets('an adjust-sheet edit that keeps the slot on screen keeps the '
        'dance-start mark (issue #1659)', (tester) async {
      final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
      await pumpPushed(
        tester,
        program: _program([
          _slot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            walkthroughMinutes: 3,
            danceMinutes: 8,
          ),
        ]),
        data: data,
        size: const Size(1200, 2000),
      );
      final danceStart = find.byKey(const ValueKey('perform-dance-start'));
      await tester.tap(danceStart);
      await tester.pump();
      expect(tester.widget<IconButton>(danceStart).isSelected, isTrue);

      await tester.tap(find.byKey(const ValueKey('perform-adjust')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('adjust-mark-performed')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('adjust-done')));
      await tester.pumpAndSettle();

      expect(tester.widget<IconButton>(danceStart).isSelected, isTrue);
    });

    for (final scale in const [1.3, 2.0, 3.0]) {
      testWidgets(
        'the bottom bar shows the clock inside its bounds at $scale× system '
        'text',
        (tester) async {
          // No walkthrough minutes, so no dance-start toggle: with it, the
          // bar is also never shorter than the toggle and its caption
          // (#3130), which `perform_stage_captions_test.dart` checks in the
          // app's fonts. This file draws the test font's full-em glyphs.
          final data = await _dataWith([
            _dance(id: 'd1', title: 'First Dance'),
          ]);
          await pumpPushed(
            tester,
            program: _program([
              _slot(id: 's1', position: 0, danceId: 'd1', danceMinutes: 8),
            ]),
            data: data,
            textScale: scale,
          );

          expect(tester.takeException(), isNull);
          final bar = tester.getRect(find.byType(BottomAppBar));
          // The bar itself grows with the system text size (A11Y-01) rather
          // than leaning on the FittedBox below to shrink the position/timing
          // lines into the fixed 80 px — but only up to the chrome cap
          // (kPerformChromeMaxTextScale), so at 3× it stays
          // at the 2× height instead of squeezing the card. At these scales
          // the lines are shrunk to fit the bar's *width* either way, so the
          // containment checks below pass with a fixed-height bar; the height
          // is what pins both behaviours.
          final capped = scale < kPerformChromeMaxTextScale
              ? scale
              : kPerformChromeMaxTextScale;
          expect(bar.height, 80 * capped);
          final clock = tester.getRect(
            find.byKey(const ValueKey('perform-clock')),
          );
          expect(bar.contains(clock.topLeft), isTrue);
          expect(bar.contains(clock.bottomRight), isTrue);
        },
      );
    }
  });

  group('dance-start toggle (issue #1659)', () {
    final danceStart = find.byKey(const ValueKey('perform-dance-start'));
    final complete = find.byKey(const ValueKey('perform-walkthrough-complete'));
    final over = find.byKey(const ValueKey('perform-over'));
    final actual = find.byKey(const ValueKey('perform-walkthrough-actual'));

    // One slot, 1 min walkthrough + 1 min dance; both thresholds are reachable
    // with a few `pump`s of the fake 1s timer.
    Future<void> pumpTimed(
      WidgetTester tester, {
      int? walkthroughMinutes = 1,
      int? danceMinutes = 1,
      bool second = false,
    }) async {
      final data = await _dataWith([
        _dance(id: 'd1', title: 'Timed Dance'),
        _dance(id: 'd2', title: 'Second Dance'),
      ]);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            walkthroughMinutes: walkthroughMinutes,
            danceMinutes: danceMinutes,
          ),
          if (second)
            _slot(
              id: 's2',
              position: 1,
              danceId: 'd2',
              walkthroughMinutes: 1,
              danceMinutes: 1,
            ),
        ]),
      );
    }

    testWidgets('is offered only when the slot has a walkthrough duration', (
      tester,
    ) async {
      await pumpTimed(tester);
      expect(danceStart, findsOneWidget);
      // Independent of elapsed time: still there well past the target.
      await tester.pump(const Duration(seconds: 200));
      expect(danceStart, findsOneWidget);
    });

    for (final w in const <int?>[null, 0]) {
      testWidgets('is absent when walkthrough minutes are $w', (tester) async {
        await pumpTimed(tester, walkthroughMinutes: w);
        expect(danceStart, findsNothing);
      });
    }

    testWidgets(
      'marking early makes "walkthrough complete" follow the mark and measures '
      '"over" from it; the readout shows the delta to plan',
      (tester) async {
        await pumpTimed(tester);
        await tester.pump(const Duration(seconds: 30));
        expect(complete, findsNothing);
        await tester.tap(danceStart);
        await tester.pump();

        expect(complete, findsOneWidget);
        expect(actual, findsOneWidget);
        expect(
          _textOf(tester, 'perform-walkthrough-actual'),
          'walkthrough 0:30 (−0:30)',
        );
        // Clock-derived "over" would fire at 120s; from the mark it is 90s.
        await tester.pump(const Duration(seconds: 60));
        expect(over, findsNothing);
        await tester.pump(const Duration(seconds: 1));
        expect(over, findsOneWidget);
        expect(complete, findsNothing);
      },
    );

    testWidgets('marking late reports how far the walkthrough ran over', (
      tester,
    ) async {
      await pumpTimed(tester);
      await tester.pump(const Duration(seconds: 90));
      await tester.tap(danceStart);
      await tester.pump();
      expect(
        _textOf(tester, 'perform-walkthrough-actual'),
        'walkthrough 1:30 (+0:30)',
      );
      // Dance minutes run from the mark (90s), so 90 + 60 = 150s, not 120s.
      await tester.pump(const Duration(seconds: 59));
      expect(over, findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(over, findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(over, findsOneWidget);
    });

    testWidgets(
      'a second tap undoes the mark and restores the automatic cues',
      (tester) async {
        await pumpTimed(tester);
        await tester.pump(const Duration(seconds: 30));
        await tester.tap(danceStart);
        await tester.pump();
        expect(complete, findsOneWidget);
        await tester.tap(danceStart);
        await tester.pump();
        expect(complete, findsNothing);
        expect(actual, findsNothing);
        // Back on the clock: walkthrough cue at 61s, "over" at 121s.
        await tester.pump(const Duration(seconds: 31));
        expect(complete, findsOneWidget);
        await tester.pump(const Duration(seconds: 60));
        expect(over, findsOneWidget);
      },
    );

    testWidgets(
      'pressing after "over" clears it; undo brings it straight back',
      (tester) async {
        await pumpTimed(tester);
        await tester.pump(const Duration(seconds: 125));
        expect(over, findsOneWidget);
        await tester.tap(danceStart);
        await tester.pump();
        expect(over, findsNothing);
        expect(complete, findsOneWidget);
        // Re-measured from the mark: over again 60s (+1) after pressing.
        await tester.pump(const Duration(seconds: 60));
        expect(over, findsNothing);
        await tester.pump(const Duration(seconds: 1));
        expect(over, findsOneWidget);
        await tester.tap(danceStart);
        await tester.pump();
        expect(over, findsOneWidget);
        expect(actual, findsNothing);
      },
    );

    testWidgets('can be pressed while the timers are paused', (tester) async {
      await pumpTimed(tester);
      await tester.pump(const Duration(seconds: 40));
      await tester.tap(find.byKey(const ValueKey('perform-timer-pause')));
      await tester.pump();
      await tester.tap(danceStart);
      await tester.pump();
      // Records the frozen slot time, not zero and not a later one.
      expect(
        _textOf(tester, 'perform-walkthrough-actual'),
        'walkthrough 0:40 (−0:20)',
      );
      await tester.pump(const Duration(seconds: 30));
      expect(
        _textOf(tester, 'perform-walkthrough-actual'),
        'walkthrough 0:40 (−0:20)',
      );
    });

    testWidgets('resets with the per-slot timer on next, prev and alt-swap '
        'navigation', (tester) async {
      await pumpTimed(tester, second: true);
      await tester.tap(danceStart);
      await tester.pump();
      expect(actual, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pump();
      expect(actual, findsNothing);
      expect(
        tester.widget<IconButton>(danceStart).isSelected,
        isFalse,
        reason: 'the new slot starts unused',
      );
      await tester.tap(danceStart);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('perform-prev')));
      await tester.pump();
      expect(actual, findsNothing);
    });

    for (final width in const [360.0]) {
      testWidgets('keeps a 44px target beside the widest (marked) readout at '
          '${width.toInt()}px with no overflow', (tester) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'Timed Dance')]);
        await _pumpProgram(
          tester,
          data: data,
          surfaceSize: Size(width, 900),
          program: _program([
            _slot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              walkthroughMinutes: 10,
              danceMinutes: 45,
            ),
          ]),
        );
        await tester.pump(const Duration(seconds: 100));
        await tester.tap(danceStart);
        await tester.pump();
        // Marked adds the delta text and the walkthrough-complete cue: the
        // longest the readout gets, so the scale-down path is certainly taken.
        expect(actual, findsOneWidget);
        expect(complete, findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(tester.getRect(danceStart).size, const Size(44, 44));
        // The readout is squeezed into what is left beside the button.
        final bar = tester.getRect(find.byType(BottomAppBar));
        final clock = tester.getRect(
          find.byKey(const ValueKey('perform-clock')),
        );
        expect(clock.right, lessThanOrEqualTo(tester.getRect(danceStart).left));
        expect(bar.contains(tester.getRect(danceStart).bottomRight), isTrue);
      });
    }

    for (final c in const [
      (id: 's1', applied: true, name: 'the slot it was set on'),
      (id: 's2', applied: false, name: 'a different slot (alternate/edited)'),
      (id: null, applied: false, name: 'no slot id'),
    ]) {
      testWidgets('a resumed mark is applied only to ${c.name}', (
        tester,
      ) async {
        final data = await _dataWith([_dance(id: 'd1', title: 'Timed Dance')]);
        await _pumpProgram(
          tester,
          data: data,
          program: _program([
            _slot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              walkthroughMinutes: 1,
              danceMinutes: 1,
            ),
          ]),
          initialWalkthroughEndedAtSlotSeconds: 20,
          initialWalkthroughEndedSlotId: c.id,
        );
        expect(tester.widget<IconButton>(danceStart).isSelected, c.applied);
        expect(actual, c.applied ? findsOneWidget : findsNothing);
      });
    }

    testWidgets(
      're-entry after marking an ALTERNATE returns to that alternate with its '
      'mark (#3084)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 2000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Primary Dance'));
        await repos.dances.create(_dance(id: 'd2', title: 'Alternate Dance'));
        await repos.programs.create(
          _program([
            _slot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              walkthroughMinutes: 1,
              danceMinutes: 1,
            ),
            _slot(
              id: 's2',
              position: 1,
              danceId: 'd2',
              isAlt: true,
              walkthroughMinutes: 1,
              danceMinutes: 1,
            ),
          ]),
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
            home: const ProgramSummaryScreen(programId: 'p1'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('summary-perform')));
        await tester.pumpAndSettle();

        // Swap to the alternate, then mark it.
        await tester.tap(find.byKey(const ValueKey('perform-alt-swap')));
        await tester.pump();
        await tester.tap(danceStart);
        await tester.pump();
        expect(tester.widget<IconButton>(danceStart).isSelected, isTrue);
        // Paused, so the mark reads back exactly.
        await tester.tap(find.byKey(const ValueKey('perform-timer-pause')));
        await tester.pump();
        final markBefore = _textOf(tester, 'perform-walkthrough-actual');

        await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
        await tester.pumpAndSettle();

        // Re-entry returns to the alternate that was showing, with its mark
        // (#3084); it used to show the primary and drop the mark. A mark that
        // never follows another slot is covered by "a resumed mark is applied
        // only to …" above and by perform_exact_card_resume_test.dart.
        await tester.tap(find.byKey(const ValueKey('summary-perform')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(PerformCard),
            matching: find.text('Alternate Dance'),
          ),
          findsOneWidget,
        );
        expect(tester.widget<IconButton>(danceStart).isSelected, isTrue);
        expect(_textOf(tester, 'perform-walkthrough-actual'), markBefore);
      },
    );

    testWidgets('records slot-elapsed time, not the program clock', (
      tester,
    ) async {
      await pumpTimed(tester, second: true);
      await tester.pump(const Duration(seconds: 20));
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      await tester.tap(danceStart);
      await tester.pump();
      // Program clock is ~0:30 here; the slot has only run ~0:10.
      expect(
        _textOf(tester, 'perform-walkthrough-actual'),
        'walkthrough ${_textOf(tester, 'perform-slot-elapsed')} (−0:50)',
      );
    });

    testWidgets('exposes toggled state, tooltip and label to AT', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpTimed(tester);
      expect(
        tester.getSemantics(danceStart),
        isSemantics(
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
          hasToggledState: true,
          isToggled: false,
          tooltip: 'Walkthrough done — start the dance',
        ),
      );
      await tester.tap(danceStart);
      await tester.pump();
      expect(
        tester.getSemantics(danceStart),
        isSemantics(
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
          hasToggledState: true,
          isToggled: true,
          tooltip: 'Dance started — tap to undo',
        ),
      );
      final button = tester.widget<IconButton>(danceStart);
      expect(button.isSelected, isTrue);
      expect(
        (button.icon as Icon).icon != (button.selectedIcon as Icon).icon,
        isTrue,
        reason: 'filled vs outlined glyph: colour is never the only signal',
      );
      handle.dispose();
    });

    testWidgets('the timing line label voices the mark and its delta', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpTimed(tester);
      await tester.pump(const Duration(seconds: 90));
      await tester.tap(danceStart);
      await tester.pump();
      expect(
        find.bySemanticsLabel(
          RegExp('walkthrough ended at 1:30, 0:30 over plan'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    for (final scheme in {
      'light': AppColorSchemes.light,
      'dark': AppColorSchemes.dark,
      'stage (high contrast)': AppColorSchemes.highContrast,
    }.entries) {
      test('active and idle colours meet contrast in ${scheme.key}', () {
        final c = scheme.value;
        // Glyph on its filled circle (used) and on the bar (unused).
        expect(Wcag.meetsAA(c.onTertiary, c.tertiary), isTrue);
        expect(Wcag.meetsAA(c.onSurface, c.surface), isTrue);
        // The circle itself must read against the bar (non-text, 3:1).
        expect(
          Wcag.meetsAA(c.tertiary, c.surface, largeOrNonText: true),
          isTrue,
        );
        expect(
          Wcag.meetsAA(c.outline, c.surface, largeOrNonText: true),
          isTrue,
        );
      });
    }

    testWidgets('re-entry through the summary launcher keeps the mark', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await repos.programs.create(
        _program([
          _slot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            walkthroughMinutes: 1,
            danceMinutes: 1,
          ),
        ]),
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
          home: const ProgramSummaryScreen(programId: 'p1'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 20));
      await tester.tap(danceStart);
      await tester.pump();
      // `pumpAndSettle` on entry may have ticked the fake clock, so capture the
      // exact text rather than hard-coding the second.
      final before = _textOf(tester, 'perform-walkthrough-actual');
      expect(before, startsWith('walkthrough 0:2'));

      await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(danceStart).isSelected, isTrue);
      expect(_textOf(tester, 'perform-walkthrough-actual'), before);
    });
  });

  group('program dialect override (issue #1554)', () {
    Future<DialectLibraryController> library() async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      final controller = DialectLibraryController(repos.settings);
      await controller.load();
      addTearDown(controller.dispose);
      return controller;
    }

    Future<void> pumpWithProgramDialect(
      WidgetTester tester,
      DialectLibraryController controller, {
      String? programDialect,
    }) async {
      final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1'),
        ]).copyWith(dialectName: programDialect),
        // The app dialect is Larks/Robins; the program asks for another.
        activeDialect: Dialect.larksRobins,
        dialectLibrary: controller,
      );
    }

    Future<void> pickInQuickSwitch(WidgetTester tester, String name) async {
      await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('dialect-quick-switch-$name')));
      await tester.pumpAndSettle();
    }

    for (final configured in [
      null,
      'Leads/Follows',
      'Contra only',
      'Missing everywhere',
    ]) {
      testWidgets(
        'per-form session choices survive navigation with program $configured',
        (tester) async {
          final repos = openTestRepositories();
          await repos.ensureMigrated();
          final libraries = DialectLibraries(repos.settings);
          await libraries.load();
          addTearDown(libraries.dispose);
          await libraries.contra.upsert(
            Dialect.leadsFollows.copyWith(name: 'Contra only'),
          );
          for (final form in DanceForm.values) {
            await libraries
                .forForm(form)
                .upsert(
                  Dialect(
                    name: 'Shared name',
                    roles: {'role2': RoleTerm('${form.name} bird')},
                  ),
                );
          }
          final settingsBefore = {
            for (final key in dialectSettingKeys)
              key: await repos.settings.get(key),
          };
          final data = await _dataWith(
            [
              _dance(id: 'c', title: 'Contra Dance'),
              _dance(
                id: 'e',
                title: 'English Dance',
              ).copyWith(form: DanceForm.ecd),
              _dance(
                id: 'q',
                title: 'Square Dance',
              ).copyWith(form: DanceForm.square),
            ],
            synced: {'e', 'q'},
            repositories: repos,
          );
          final program = _program([
            _slot(id: 'c', position: 0, danceId: 'c'),
            _slot(id: 'e', position: 1, danceId: 'e'),
            _slot(id: 'q', position: 2, danceId: 'q'),
            _slot(id: 't', position: 3, text: 'Gents wait'),
            _slot(id: 'b', position: 4, text: Program.breakSlotText),
          ]).copyWith(dialectName: configured);
          await repos.programs.create(program);
          final savedBefore = await repos.programs.getById(program.id);

          Future<void> open() => _pumpProgram(
            tester,
            program: program,
            data: data,
            dialectLibraries: libraries,
            repositories: repos,
          );
          Future<void> move(String direction) async {
            await tester.tap(find.byKey(ValueKey('perform-$direction')));
            await tester.pumpAndSettle();
          }

          Future<void> checked(String name) async {
            await tester.tap(
              find.byKey(const ValueKey('dialect-quick-switch')),
            );
            await tester.pumpAndSettle();
            expect(find.text('This performance only'), findsOneWidget);
            expect(
              tester
                  .widget<CheckedPopupMenuItem<String>>(
                    find.byKey(ValueKey('dialect-quick-switch-$name')),
                  )
                  .checked,
              isTrue,
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
          }

          final contraInitial = configured == 'Contra only'
              ? 'Contra only'
              : configured == 'Leads/Follows'
              ? configured!
              : 'Larks/Robins';
          final otherInitial = configured == 'Leads/Follows'
              ? configured!
              : 'Larks/Robins';
          await open();
          await checked(contraInitial);
          await pickInQuickSwitch(tester, 'Shared name');
          expect(find.text('contra birds chain'), findsOneWidget);
          await move('next');
          await checked(otherInitial);
          await pickInQuickSwitch(tester, 'Canonical');
          expect(find.text('role2s chain'), findsOneWidget);
          await move('next');
          await checked(otherInitial);
          await pickInQuickSwitch(tester, 'Leads/Follows');
          expect(find.text('follows chain'), findsOneWidget);
          await move('prev');
          await checked('Canonical');
          await move('prev');
          await checked('Shared name');
          expect(find.text('contra birds chain'), findsOneWidget);
          await move('next');
          await move('next');
          await move('next');
          await checked('Shared name');
          await pickInQuickSwitch(tester, 'Leads/Follows');
          expect(find.text('Leads wait'), findsOneWidget);
          await move('next');
          await checked('Leads/Follows'); // A break has no dance: Contra.
          await pickInQuickSwitch(tester, 'Canonical');
          await move('prev');
          expect(find.text('Role1s wait'), findsOneWidget);
          await move('prev');
          await move('prev');
          await checked('Canonical'); // English's independent choice.
          expect({
            for (final key in dialectSettingKeys)
              key: await repos.settings.get(key),
          }, settingsBefore);
          for (final form in DanceForm.values) {
            expect(libraries.forForm(form).activeName, isNull);
          }
          expect(await repos.programs.getById(program.id), savedBefore);
          await tester.pumpWidget(const SizedBox.shrink());
          await open();
          await checked(contraInitial);
          await move('next');
          await checked(otherInitial);
        },
      );
    }

    testWidgets('renders the program dialect, not the app dialect', (
      tester,
    ) async {
      final controller = await library();
      final before = controller.activeName;
      await pumpWithProgramDialect(
        tester,
        controller,
        programDialect: 'Leads/Follows',
      );

      expect(find.text('follows chain'), findsOneWidget);
      expect(find.text('robins chain'), findsNothing);
      expect(controller.activeName, before);
    });

    testWidgets('each dance looks the program dialect up in its own form', (
      tester,
    ) async {
      final controller = await library();
      await controller.upsert(
        Dialect(name: 'Contra words', roles: const {'role2': RoleTerm('wren')}),
      );
      final data = await _dataWith(
        [
          _dance(id: 'd1', title: 'First Dance'),
          _dance(
            id: 'd2',
            title: 'English Dance',
          ).copyWith(form: DanceForm.ecd),
        ],
        synced: {'d2'},
      );
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1'),
          _slot(id: 's2', position: 1, danceId: 'd2'),
        ]).copyWith(dialectName: 'Contra words'),
        activeDialect: Dialect.leadsFollows,
        dialectLibrary: controller,
      );

      expect(find.text('wrens chain'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pumpAndSettle();
      // English country dance has no dialect of that name, so the dance
      // reads in that form's active dialect.
      expect(find.text('English Dance'), findsOneWidget);
      expect(find.text('follows chain'), findsOneWidget);
      expect(find.text('wrens chain'), findsNothing);
    });

    testWidgets('the jump list and the adjust sheet use the program dialect '
        'too', (tester) async {
      // A free-text slot is labelled through the dialect (discouraged terms
      // become the dialect's roles). The dance slot comes first so the label
      // only appears inside the two sheets, which read the dialect at two
      // different places from the card.
      final controller = await library();
      final data = await _dataWith([_dance(id: 'd1', title: 'First Dance')]);
      await _pumpProgram(
        tester,
        data: data,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'd1'),
          _slot(id: 's2', position: 1, text: 'Gypsy with the gents'),
        ]).copyWith(dialectName: 'Leads/Follows'),
        activeDialect: Dialect.larksRobins,
        dialectLibrary: controller,
      );

      await tester.tap(find.byKey(const ValueKey('perform-jump')));
      await tester.pumpAndSettle();
      expect(find.text('Shoulder round with the leads'), findsOneWidget);
      expect(find.text('Shoulder round with the larks'), findsNothing);
      await tester.tapAt(const Offset(10, 10)); // dismiss the sheet
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('perform-adjust')));
      await tester.pumpAndSettle();
      expect(find.text('Shoulder round with the leads'), findsOneWidget);
      expect(find.text('Shoulder round with the larks'), findsNothing);
    });

    testWidgets('a program with no dialect follows the app dialect', (
      tester,
    ) async {
      final controller = await library();
      await pumpWithProgramDialect(tester, controller);

      expect(find.text('robins chain'), findsOneWidget);
      expect(find.text('follows chain'), findsNothing);
    });

    for (final name in [null, 'No Such Dialect']) {
      testWidgets(
        'a program dialect of $name keeps quick-switch choices local',
        (tester) async {
          final controller = await library();
          final before = controller.activeName;
          await pumpWithProgramDialect(
            tester,
            controller,
            programDialect: name,
          );

          expect(find.text('robins chain'), findsOneWidget);

          await pickInQuickSwitch(tester, 'Leads/Follows');
          expect(
            controller.activeName,
            before,
            reason: 'every explicit Perform choice must stay in this session',
          );
          expect(find.text('follows chain'), findsOneWidget);
        },
      );
    }

    testWidgets('the quick-switch under an override is session-local and never '
        'changes the app dialect', (tester) async {
      final controller = await library();
      final before = controller.activeName;
      await pumpWithProgramDialect(
        tester,
        controller,
        programDialect: 'Leads/Follows',
      );

      await pickInQuickSwitch(tester, 'Larks/Robins');

      expect(find.text('robins chain'), findsOneWidget);
      expect(find.text('follows chain'), findsNothing);
      expect(
        controller.activeName,
        before,
        reason: 'setActive must not run while a program dialect is in force',
      );

      // The menu now checks the effective (session) dialect.
      await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
      await tester.pumpAndSettle();
      final checked = tester.widget<CheckedPopupMenuItem<String>>(
        find.byKey(const ValueKey('dialect-quick-switch-Larks/Robins')),
      );
      expect(checked.checked, isTrue);
    });

    testWidgets('Canonical is a choice in the quick-switch: picking it shows '
        'the canonical wording for this session only', (tester) async {
      final controller = await library();
      final before = controller.activeName;
      await pumpWithProgramDialect(
        tester,
        controller,
        programDialect: 'Leads/Follows',
      );

      await pickInQuickSwitch(tester, Dialect.canonical.name);

      expect(find.text('role2s chain'), findsOneWidget);
      expect(find.text('follows chain'), findsNothing);
      expect(controller.activeName, before);
    });

    testWidgets('re-entering Perform starts from the program dialect again', (
      tester,
    ) async {
      final controller = await library();
      await pumpWithProgramDialect(
        tester,
        controller,
        programDialect: 'Leads/Follows',
      );
      await pickInQuickSwitch(tester, 'Larks/Robins');
      expect(find.text('robins chain'), findsOneWidget);

      // A fresh screen (a new State), as after leaving and re-entering.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWithProgramDialect(
        tester,
        controller,
        programDialect: 'Leads/Follows',
      );
      expect(find.text('follows chain'), findsOneWidget);
    });

    testWidgets('deleting the dialect while Perform is open falls back to the '
        'app dialect live', (tester) async {
      final controller = await library();
      await controller.upsert(Dialect.leadsFollows.copyWith(name: 'Mine'));
      await pumpWithProgramDialect(tester, controller, programDialect: 'Mine');
      expect(find.text('follows chain'), findsOneWidget);

      await controller.delete('Mine');
      await tester.pumpAndSettle();

      expect(find.text('robins chain'), findsOneWidget);
      expect(find.text('follows chain'), findsNothing);
    });

    testWidgets('a program session resolves selected library edits and stale '
        'menu choices against its configured fallback', (tester) async {
      final controller = await library();
      await controller.upsert(Dialect.canonical.copyWith(name: 'Mine'));
      await pumpWithProgramDialect(
        tester,
        controller,
        programDialect: 'Leads/Follows',
      );
      await pickInQuickSwitch(tester, 'Mine');
      expect(find.text('role2s chain'), findsOneWidget);
      await controller.upsert(
        Dialect(name: 'Mine', roles: const {'role2': RoleTerm('wren')}),
      );
      await tester.pumpAndSettle();
      expect(find.text('wrens chain'), findsOneWidget);
      await controller.rename('Mine', 'Renamed');
      await tester.pumpAndSettle();
      expect(find.text('follows chain'), findsOneWidget);
      await pickInQuickSwitch(tester, 'Renamed');
      expect(find.text('wrens chain'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
      await tester.pumpAndSettle();
      await controller.delete('Renamed');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('dialect-quick-switch-Renamed')),
      );
      await tester.pumpAndSettle();
      expect(find.text('follows chain'), findsOneWidget);
      expect(controller.activeName, isNull);
      expect(controller.customByName('Renamed'), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('matches a dialect whose in-memory name is not yet '
        'NFC-normalized', (tester) async {
      final controller = await library();
      // The program stores the NFC name (the repository normalizes it); the
      // in-memory library can still hold the decomposed spelling until reload.
      await controller.upsert(
        Dialect.leadsFollows.copyWith(name: 'Café Calls'),
      );
      await pumpWithProgramDialect(
        tester,
        controller,
        programDialect: 'Café Calls',
      );

      expect(find.text('follows chain'), findsOneWidget);
    });
  });

  group('a program that mixes forms (ADR-006 S5)', () {
    testWidgets('names the dance\'s form beside its formation', (tester) async {
      final english = _dance(id: 'e', title: 'Hole in the Wall').copyWith(
        form: DanceForm.ecd,
        formation: const Formation(FormationShape.dupleMinor),
        figures: [
          Figure(move: 'ecd_siding', params: const {'beats': 8}),
        ],
      );
      final contra = _dance(id: 'c', title: 'Contra One');
      final data = await _dataWith([english, contra]);
      await _pumpProgram(
        tester,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'e'),
          _slot(id: 's2', position: 1, danceId: 'c'),
        ]),
        data: data,
      );
      expect(
        find.textContaining('English (ECD) · Duple minor'),
        findsOneWidget,
      );
    });

    testWidgets('a dance in Recently deleted makes no mix', (tester) async {
      final english = _dance(id: 'e', title: 'Hole in the Wall').copyWith(
        form: DanceForm.ecd,
        formation: const Formation(FormationShape.dupleMinor),
        figures: [
          Figure(move: 'ecd_siding', params: const {'beats': 8}),
        ],
        deletedAt: DateTime.utc(2026, 2),
      );
      final contra = _dance(id: 'c', title: 'Contra One');
      final data = await _dataWith([contra]);
      await _pumpProgram(
        tester,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'e'),
          _slot(id: 's2', position: 1, danceId: 'c'),
        ]),
        data: data,
        danceOverrides: {english.id: english},
      );
      expect(find.textContaining('English (ECD) ·'), findsNothing);
    });

    testWidgets('a dance in Recently deleted names no form in a mixed '
        'program', (tester) async {
      final gone = _dance(id: 'g', title: 'Gone Dance').copyWith(
        form: DanceForm.ecd,
        formation: const Formation(FormationShape.dupleMinor),
        figures: [
          Figure(move: 'ecd_siding', params: const {'beats': 8}),
        ],
        deletedAt: DateTime.utc(2026, 2),
      );
      final english = _dance(id: 'e', title: 'Hole in the Wall').copyWith(
        form: DanceForm.ecd,
        formation: const Formation(FormationShape.dupleMinor),
        figures: [
          Figure(move: 'ecd_siding', params: const {'beats': 8}),
        ],
      );
      final contra = _dance(id: 'c', title: 'Contra One');
      final data = await _dataWith([english, contra]);
      await _pumpProgram(
        tester,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'g'),
          _slot(id: 's2', position: 1, danceId: 'e'),
          _slot(id: 's3', position: 2, danceId: 'c'),
        ]),
        data: data,
        danceOverrides: {gone.id: gone},
      );
      // The first card is the deleted dance's.
      expect(find.textContaining('English (ECD) ·'), findsNothing);
    });

    testWidgets('a program of one form names none', (tester) async {
      final data = await _dataWith([
        _dance(id: 'a', title: 'A'),
        _dance(id: 'b', title: 'B'),
      ]);
      await _pumpProgram(
        tester,
        program: _program([
          _slot(id: 's1', position: 0, danceId: 'a'),
          _slot(id: 's2', position: 1, danceId: 'b'),
        ]),
        data: data,
      );
      expect(find.textContaining('Contra ·'), findsNothing);
    });
  });

  // #3154: in program Perform the left and right 56 dp are edge hit zones that
  // change dance; the no-figures Show walkthrough button must sit clear of both.
  group('Show walkthrough button clears the edge zones', () {
    const sizes = <Size>[
      Size(360, 780),
      Size(390, 844),
      Size(1024, 768),
      Size(1400, 2400),
    ];
    for (final size in sizes) {
      for (final autoSize in [true, false]) {
        for (final scale in [1.0, 2.0, 3.12]) {
          testWidgets('middle slot ${size.width.toInt()}x${size.height.toInt()} '
              'autoSize=$autoSize text ${scale}x', (tester) async {
            final data = await _dataWith([
              _dance(id: 'd1', title: 'First Dance'),
              _dance(
                id: 'd2',
                title: 'Middle Dance',
              ).copyWith(figures: const [], walkthrough: 'Slow circle left'),
              _dance(id: 'd3', title: 'Last Dance'),
            ]);
            await _pumpProgram(
              tester,
              surfaceSize: size,
              autoSize: autoSize,
              systemTextScale: scale,
              data: data,
              program: _program([
                _slot(id: 's1', position: 0, danceId: 'd1'),
                _slot(id: 's2', position: 1, danceId: 'd2'),
                _slot(id: 's3', position: 2, danceId: 'd3'),
              ]),
            );
            await tester.tap(find.byKey(const ValueKey('perform-next')));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(seconds: 5));
            final button = find.byKey(
              const ValueKey('perform-card-show-walkthrough'),
            );
            expect(button, findsOneWidget);
            // A long card scrolls, so bring the button on screen to tap it.
            // At the largest text the wrapped button is taller than the
            // viewport, so bring its icon, not its middle, on screen.
            final icon = find.descendant(
              of: button,
              matching: find.byIcon(Icons.menu_book_outlined),
            );
            await tester.ensureVisible(icon);
            await tester.pump();
            final rect = tester.getRect(button);
            final probeY = tester.getCenter(icon).dy;
            // Neither end of the button is inside an edge zone.
            expect(rect.left, greaterThanOrEqualTo(kPerformEdgeZoneWidth));
            expect(
              rect.right,
              lessThanOrEqualTo(size.width - kPerformEdgeZoneWidth),
            );
            final probes = <String, Offset>{
              'icon': tester.getCenter(icon),
              'left end': Offset(rect.left + 2, probeY),
              'right end': Offset(rect.right - 2, probeY),
            };
            for (final probe in probes.entries) {
              final before = _seconds(_textOf(tester, 'perform-slot-elapsed'));
              expect(before, greaterThanOrEqualTo(5), reason: probe.key);
              await tester.tapAt(probe.value);
              await tester.pump();
              expect(
                find.byType(PerformWalkthroughOverlay),
                findsOneWidget,
                reason:
                    'tap on the ${probe.key} at ${probe.value} (button $rect) opens the walkthrough',
              );
              expect(find.text('Middle Dance'), findsWidgets);
              expect(
                _seconds(_textOf(tester, 'perform-slot-elapsed')),
                greaterThanOrEqualTo(before),
                reason: 'tap on the ${probe.key} leaves the slot timer',
              );
              await tester.tap(
                find.byKey(const ValueKey('perform-walkthrough-close')),
              );
              await tester.pumpAndSettle();
              expect(find.byType(PerformWalkthroughOverlay), findsNothing);
            }
            // Control: an empty part of each edge zone still changes dance.
            final prevZone = tester.getRect(
              find.byKey(const ValueKey('perform-edge-prev')),
            );
            expect(prevZone.width, kPerformEdgeZoneWidth);
            await tester.tapAt(Offset(prevZone.center.dx, prevZone.bottom - 8));
            await tester.pumpAndSettle();
            expect(find.text('First Dance'), findsWidgets);
            expect(find.text('Middle Dance'), findsNothing);
            await tester.tap(find.byKey(const ValueKey('perform-next')));
            await tester.pumpAndSettle();
            final nextZone = tester.getRect(
              find.byKey(const ValueKey('perform-edge-next')),
            );
            await tester.tapAt(Offset(nextZone.center.dx, nextZone.bottom - 8));
            await tester.pumpAndSettle();
            expect(find.text('Last Dance'), findsWidgets);
            expect(find.text('Middle Dance'), findsNothing);
          });
        }
      }
    }
  });
}
