import 'dart:math' as math;

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/canonical_discouraged_terms_scope.dart';
import 'package:compendium_app/src/data/formation_colors_controller.dart';
import 'package:compendium_app/src/data/formation_colors_scope.dart';
import 'package:compendium_app/src/data/reduce_motion_scope.dart';
import 'package:compendium_app/src/screens/perform_card.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/theme/set_list_accents.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/formation_color_badge.dart';
import 'package:compendium_app/src/widgets/program_status_chip.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';

final _renderer = FigureRenderer(contraTaxonomy);
final _now = DateTime.utc(2026, 1, 1);

Dance _dance({FigureSource? figuresSource, TunesSource? tunesSource}) => Dance(
  id: 'd1',
  title: 'Test Dance',
  form: DanceForm.contra,
  formation: const Formation(FormationShape.becketCw),
  figuresSource: figuresSource,
  tunesSource: tunesSource,
  createdAt: _now,
  updatedAt: _now,
);

Future<FormationColorsController> _controllerWith(Color? override) async {
  final repos = openTestRepositories();
  await repos.ensureMigrated();
  final controller = FormationColorsController(repos.settings);
  await controller.load();
  if (override != null) {
    await controller.setColor(FormationShape.becketCw, override);
  }
  return controller;
}

Future<void> _pump(WidgetTester tester, FormationColorsController c) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,

      home: Scaffold(
        body: FormationColorsScope(
          controller: c,
          child: PerformCard(
            dance: _dance(),
            renderer: _renderer,
            dialect: Dialect.larksRobins,
            textScale: 1.0,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('unreadable figures', () {
    const warning = "These figures can't be read.";
    const raw = '[{"private-stored-figure":';

    Future<void> pumpCard(
      WidgetTester tester,
      Dance dance, {
      ColorScheme? scheme,
      bool autoSize = false,
      double systemScale = 1,
      Locale locale = const Locale('en'),
      ScrollController? scrollController,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          theme: AppTheme.fromScheme(scheme ?? AppColorSchemes.light),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(systemScale)),
            child: Scaffold(
              body: PerformCard(
                key: ObjectKey(dance),
                dance: dance,
                renderer: _renderer,
                dialect: Dialect.larksRobins,
                textScale: 1,
                autoSize: autoSize,
                callerNote: 'Usable slot cue',
                scrollController: scrollController,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final entry in {
      'light': AppColorSchemes.light,
      'dark': AppColorSchemes.dark,
      'high contrast': AppColorSchemes.highContrast,
    }.entries) {
      testWidgets('typed warning and notes are readable in ${entry.key}', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(1400, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();
        final dance = _dance(
          figuresSource: const UnreadableFigures(raw),
        ).copyWith(callingNotes: 'Usable calling cue');
        await pumpCard(tester, dance, scheme: entry.value);

        expect(find.text(warning), findsOneWidget);
        expect(find.bySemanticsLabel(warning), findsOneWidget);
        expect(find.text('No figures yet.'), findsNothing);
        expect(find.bySemanticsLabel('No figures yet.'), findsNothing);
        expect(find.text('Usable calling cue'), findsOneWidget);
        expect(find.textContaining('Usable slot cue'), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('Usable slot cue')),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Usable calling cue'), findsOneWidget);
        expect(find.textContaining('private-stored-figure'), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp('private-stored-figure')),
          findsNothing,
        );
        final text = tester.widget<Text>(find.text(warning));
        final context = tester.element(find.text(warning));
        expect(
          Wcag.meetsAA(
            text.style!.color!,
            Theme.of(context).scaffoldBackgroundColor,
          ),
          isTrue,
        );
        expect(dance.figuresSource, const UnreadableFigures(raw));
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }

    testWidgets(
      'readable empty, notes, figures and unreadable tunes do not warn',
      (tester) async {
        final semantics = tester.ensureSemantics();
        for (final dance in [
          _dance(),
          _dance().copyWith(callingNotes: 'Notes only'),
          _dance().copyWith(
            figures: [
              Figure(move: 'custom', params: {'text': 'Usable figure'}),
            ],
          ),
          _dance(tunesSource: const UnreadableTunes('[1]')),
        ]) {
          await pumpCard(tester, dance);
          expect(find.text(warning), findsNothing);
          expect(find.bySemanticsLabel(warning), findsNothing);
          expect(find.text('No figures yet.'), switch (dance.figuresSource) {
            DecodedFigures(:final figures) when figures.isEmpty =>
              findsOneWidget,
            _ => findsNothing,
          });
          expect(tester.takeException(), isNull);
        }
        semantics.dispose();
      },
    );

    testWidgets('auto-fit measures the translated warning with the notes', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(480, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpCard(
        tester,
        _dance(
          figuresSource: const UnreadableFigures(raw),
        ).copyWith(callingNotes: 'Last calling cue'),
        autoSize: true,
        locale: const Locale('de'),
        scrollController: scroll,
      );
      final context = tester.element(find.byType(PerformCard));
      final translated = AppLocalizations.of(context).danceFiguresUnreadable;
      expect(find.text(translated), findsOneWidget);
      expect(scroll.position.maxScrollExtent, lessThanOrEqualTo(1));
      expect(
        tester.getBottomLeft(find.text('Last calling cue')).dy,
        lessThanOrEqualTo(800),
      );
      expect(
        tester.getTopLeft(find.text('Last calling cue')).dy,
        greaterThan(tester.getBottomLeft(find.text(translated)).dy),
        reason: 'fit must reserve space for the whole warning before the notes',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('2x long translation and all cues remain scroll reachable', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final semantics = tester.ensureSemantics();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final notes =
          '${List.filled(18, 'Usable calling cue.').join(' ')} End cue';
      await pumpCard(
        tester,
        _dance(
          figuresSource: const UnreadableFigures(raw),
        ).copyWith(callingNotes: notes),
        autoSize: true,
        systemScale: 2,
        locale: const Locale('de'),
        scrollController: scroll,
      );
      final context = tester.element(find.byType(PerformCard));
      final translated = AppLocalizations.of(context).danceFiguresUnreadable;
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      await tester.ensureVisible(find.text(translated));
      await tester.pumpAndSettle();
      expect(find.text(translated).hitTestable(), findsOneWidget);
      expect(find.bySemanticsLabel(translated), findsOneWidget);
      await tester.ensureVisible(find.textContaining('Usable slot cue'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Usable slot cue').hitTestable(),
        findsOneWidget,
      );
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.text(notes)).dy, lessThanOrEqualTo(480));
      expect(tester.getBottomLeft(find.text(notes)).dy, greaterThan(0));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });

  group('calling notes before the empty-figures placeholder', () {
    const placeholder = 'No figures yet.';
    const warning = "These figures can't be read.";

    Future<void> pumpCard(
      WidgetTester tester,
      Dance dance, {
      ColorScheme? scheme,
      double systemScale = 1,
      String? callerNote,
      bool autoSize = false,
      VoidCallback? onShowWalkthrough,
      bool walkthroughOpen = false,
      Size size = const Size(1400, 2400),
    }) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          theme: AppTheme.fromScheme(scheme ?? AppColorSchemes.light),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(systemScale)),
            child: Scaffold(
              body: PerformCard(
                key: ObjectKey(dance),
                dance: dance,
                renderer: _renderer,
                dialect: Dialect.larksRobins,
                textScale: 1,
                autoSize: autoSize,
                callerNote: callerNote,
                onShowWalkthrough: onShowWalkthrough,
                walkthroughOpen: walkthroughOpen,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('notes-only: the heading sits above the placeholder', (
      tester,
    ) async {
      await pumpCard(tester, _dance().copyWith(callingNotes: 'Teach by ear'));
      expect(find.text('Calling notes'), findsOneWidget);
      expect(find.text('Teach by ear'), findsOneWidget);
      expect(find.text(placeholder), findsOneWidget);
      final heading = tester.getRect(find.text('Calling notes'));
      final notes = tester.getRect(find.text('Teach by ear'));
      final empty = tester.getRect(find.text(placeholder));
      expect(heading.top, lessThan(notes.top));
      expect(notes.bottom, lessThanOrEqualTo(empty.top));
    });

    testWidgets('the placeholder is quieter than the notes', (tester) async {
      await pumpCard(
        tester,
        _dance().copyWith(callingNotes: 'Teach by ear'),
        scheme: AppColorSchemes.dark,
      );
      final notes = tester.widget<Text>(find.text('Teach by ear'));
      final empty = tester.widget<Text>(find.text(placeholder));
      final scheme = AppColorSchemes.dark;
      expect(empty.style!.color, scheme.onSurfaceVariant);
      expect(empty.style!.fontSize!, lessThan(notes.style!.fontSize!));
      expect(
        Wcag.contrastRatio(
          empty.style!.color!,
          Theme.of(
            tester.element(find.text(placeholder)),
          ).scaffoldBackgroundColor,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('whitespace-only notes: no heading, placeholder stays', (
      tester,
    ) async {
      await pumpCard(tester, _dance().copyWith(callingNotes: '  \n\t \n'));
      expect(find.text('Calling notes'), findsNothing);
      expect(find.text(placeholder), findsOneWidget);
    });

    testWidgets('notes render as stored, indentation kept', (tester) async {
      const notes = '  indented line\nsecond';
      await pumpCard(tester, _dance().copyWith(callingNotes: notes));
      expect(find.text('Calling notes'), findsOneWidget);
      expect(find.text(notes), findsOneWidget);
    });

    testWidgets('unreadable plus notes: error-coloured warning comes first', (
      tester,
    ) async {
      await pumpCard(
        tester,
        _dance(
          figuresSource: const UnreadableFigures('[{'),
        ).copyWith(callingNotes: 'Usable calling cue'),
      );
      final context = tester.element(find.byType(PerformCard));
      expect(
        tester.widget<Text>(find.text(warning)).style!.color,
        Theme.of(context).colorScheme.error,
      );
      expect(find.text(placeholder), findsNothing);
      expect(
        tester.getRect(find.text(warning)).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Calling notes')).top),
      );
    });

    testWidgets('custom-only figures are not empty: no placeholder', (
      tester,
    ) async {
      await pumpCard(
        tester,
        _dance().copyWith(
          callingNotes: 'Teach by ear',
          figures: [
            Figure(move: 'custom', params: {'text': 'Usable figure'}),
          ],
        ),
      );
      expect(find.text(placeholder), findsNothing);
      expect(find.text('Usable figure'), findsOneWidget);
      final figure = tester.getRect(find.text('Usable figure'));
      final heading = tester.getRect(find.text('Calling notes'));
      expect(figure.bottom, lessThanOrEqualTo(heading.top));
    });

    testWidgets('truly empty dance is unchanged', (tester) async {
      await pumpCard(tester, _dance());
      expect(find.text(placeholder), findsOneWidget);
      expect(find.text('Calling notes'), findsNothing);
    });

    testWidgets('slot note stays above everything', (tester) async {
      await pumpCard(
        tester,
        _dance().copyWith(callingNotes: 'Teach by ear'),
        callerNote: 'Slot cue',
      );
      expect(
        tester
            .getRect(find.byKey(const ValueKey('perform-slot-caller-note')))
            .bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Calling notes')).top),
      );
    });

    testWidgets('auto-fit floor: the placeholder never renders below OS body', (
      tester,
    ) async {
      final notes = List.filled(60, 'Usable calling cue.').join(' ');
      await pumpCard(
        tester,
        _dance().copyWith(callingNotes: notes),
        autoSize: true,
        size: const Size(320, 480),
      );
      final context = tester.element(find.text(placeholder));
      final body = Theme.of(context).textTheme.bodyLarge!.fontSize!;
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text(placeholder),
      );
      expect(paragraph.textScaler.scale(18), greaterThanOrEqualTo(body));
      expect(tester.takeException(), isNull);
    });

    group('walkthrough pointer', () {
      const pointer = 'No figures yet. This dance has a walkthrough.';
      final custom = [
        Figure(move: 'custom', params: {'text': 'Usable figure'}),
      ];

      testWidgets('shown only for empty figures plus a non-blank walkthrough', (
        tester,
      ) async {
        for (final (figures, walkthrough, shown) in [
          (<Figure>[], 'Slow circle left', true),
          (<Figure>[], '  \n ', false),
          (<Figure>[], '', false),
          (custom, 'Slow circle left', false),
          (custom, '', false),
        ]) {
          await pumpCard(
            tester,
            _dance().copyWith(figures: figures, walkthrough: walkthrough),
            onShowWalkthrough: () {},
          );
          expect(
            find.text(pointer),
            shown ? findsOneWidget : findsNothing,
            reason: '$figures / "$walkthrough"',
          );
          expect(
            find.text('Show walkthrough'),
            shown ? findsOneWidget : findsNothing,
          );
          // The plain placeholder never doubles up with the pointer line.
          expect(
            find.text(placeholder),
            figures.isEmpty && !shown ? findsOneWidget : findsNothing,
          );
        }
      });

      testWidgets('the button calls the handler it was given', (tester) async {
        var calls = 0;
        await pumpCard(
          tester,
          _dance().copyWith(walkthrough: 'Slow circle left'),
          onShowWalkthrough: () => calls++,
        );
        await tester.tap(find.text('Show walkthrough'));
        expect(calls, 1);
      });

      testWidgets('notes come first, then the pointer', (tester) async {
        await pumpCard(
          tester,
          _dance().copyWith(
            callingNotes: 'Teach by ear',
            walkthrough: 'Slow circle left',
          ),
          onShowWalkthrough: () {},
        );
        expect(
          tester.getRect(find.text('Teach by ear')).bottom,
          lessThanOrEqualTo(tester.getRect(find.text(pointer)).top),
        );
        expect(
          tester.getRect(find.text(pointer)).bottom,
          lessThanOrEqualTo(tester.getRect(find.text('Show walkthrough')).top),
        );
      });

      for (final entry in {
        'light': AppColorSchemes.light,
        'dark': AppColorSchemes.dark,
        'high contrast': AppColorSchemes.highContrast,
      }.entries) {
        testWidgets('line and button meet contrast in ${entry.key}', (
          tester,
        ) async {
          await pumpCard(
            tester,
            _dance().copyWith(walkthrough: 'Slow circle left'),
            scheme: entry.value,
            onShowWalkthrough: () {},
          );
          final theme = Theme.of(tester.element(find.text(pointer)));
          final background = theme.scaffoldBackgroundColor;
          final line = tester.widget<Text>(find.text(pointer)).style!.color!;
          expect(
            Wcag.contrastRatio(line, background),
            greaterThanOrEqualTo(Wcag.aaText),
          );
          final button = tester.widget<TextButton>(
            find.byKey(const ValueKey('perform-card-show-walkthrough')),
          );
          final foreground =
              button.style!.foregroundColor?.resolve({}) ??
              theme.colorScheme.primary;
          expect(
            Wcag.contrastRatio(foreground, background),
            greaterThanOrEqualTo(Wcag.aaText),
          );
        });
      }

      testWidgets('no button without a handler', (tester) async {
        await pumpCard(
          tester,
          _dance().copyWith(walkthrough: 'Slow circle left'),
        );
        expect(find.text(pointer), findsOneWidget);
        expect(find.text('Show walkthrough'), findsNothing);
      });

      testWidgets('open overlay: the button keeps its place, disabled', (
        tester,
      ) async {
        final dance = _dance().copyWith(walkthrough: 'Slow circle left');
        await pumpCard(tester, dance, onShowWalkthrough: () {});
        final button = find.byKey(
          const ValueKey('perform-card-show-walkthrough'),
        );
        final closed = tester.getRect(button);
        await pumpCard(
          tester,
          dance,
          onShowWalkthrough: () {},
          walkthroughOpen: true,
        );
        expect(tester.getRect(button), closed);
        expect(tester.widget<TextButton>(button).onPressed, isNull);
      });

      testWidgets('unreadable figures get no pointer', (tester) async {
        await pumpCard(
          tester,
          _dance(
            figuresSource: const UnreadableFigures('[{'),
          ).copyWith(walkthrough: 'Slow circle left'),
          onShowWalkthrough: () {},
        );
        expect(find.text(pointer), findsNothing);
        expect(find.text('Show walkthrough'), findsNothing);
      });

      testWidgets('2x text: the pointer and button stay reachable', (
        tester,
      ) async {
        final notes = List.filled(18, 'Usable calling cue.').join(' ');
        await pumpCard(
          tester,
          _dance().copyWith(callingNotes: notes, walkthrough: 'Slow circle'),
          systemScale: 2,
          size: const Size(360, 480),
          onShowWalkthrough: () {},
        );
        await tester.ensureVisible(find.text('Show walkthrough'));
        await tester.pumpAndSettle();
        expect(find.text('Show walkthrough').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('2x text: placeholder and long notes are scroll reachable', (
      tester,
    ) async {
      final notes = '${List.filled(18, 'Usable calling cue.').join(' ')} End';
      await pumpCard(
        tester,
        _dance().copyWith(callingNotes: notes),
        systemScale: 2,
        size: const Size(360, 480),
      );
      await tester.ensureVisible(find.text(placeholder));
      await tester.pumpAndSettle();
      expect(find.text(placeholder).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('auto-fit still remeasures when typography metrics change', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final theme = ThemeData();
    Widget screen(double fontSize) => MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      themeAnimationDuration: Duration.zero,
      theme: theme.copyWith(
        textTheme: theme.textTheme.copyWith(
          displaySmall: theme.textTheme.displaySmall!.copyWith(
            fontSize: fontSize,
          ),
        ),
      ),
      home: Scaffold(
        body: PerformTextCard(
          text: 'An announcement with several phrases. ' * 20,
          textScale: 1.8,
          autoSize: true,
          renderer: _renderer,
          dialect: Dialect.larksRobins,
        ),
      ),
    );
    double scale() => MediaQuery.textScalerOf(
      tester.element(find.byKey(const ValueKey('perform-text'))),
    ).scale(1);
    await tester.pumpWidget(screen(36));
    await tester.pumpAndSettle();
    final before = scale();
    await tester.pumpWidget(screen(64));
    await tester.pumpAndSettle();
    expect(scale(), lessThan(before));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.maxScrollExtent, lessThan(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('formation label uses the contrast-safe foreground when '
      'overridden (issue #367, ruling 1)', (tester) async {
    const yellow = Color(0xFFFFEB3B); // light ⇒ expects a dark foreground
    final c = await _controllerWith(yellow);
    await _pump(tester, c);

    final label = tester.widget<Text>(find.text('Becket (CW)'));
    // The badge's readable foreground wins over the themed onSurface colour.
    expect(label.style?.color, readableForegroundOn(yellow));
    expect(label.style?.color, const Color(0xFF000000));
    // And the label is actually wrapped in the highlight badge.
    expect(
      find.ancestor(
        of: find.text('Becket (CW)'),
        matching: find.byType(FormationColorBadge),
      ),
      findsOneWidget,
    );
  });

  testWidgets('formation label is not badged when not overridden', (
    tester,
  ) async {
    final c = await _controllerWith(null);
    await _pump(tester, c);

    // No override ⇒ no highlight badge around the formation label.
    expect(
      find.ancestor(
        of: find.text('Becket (CW)'),
        matching: find.byType(FormationColorBadge),
      ),
      findsNothing,
    );
  });

  testWidgets(
    'auto-size re-measures the fit when the system text scale changes '
    '(no stale converged scale / overflow)',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final c = await _controllerWith(null);
      // A dance tall enough that the auto-fit converges to an *interior* scale
      // (strictly between min and max) that fills the viewport at text scale
      // 1.0 — so a text-scale change forces a real re-measure.
      final dance = Dance(
        id: 'd1',
        title: 'A Dance With Many Figures',
        figures: [
          for (var i = 0; i < 12; i++)
            Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
        status: DanceStatus.active,
        createdAt: _now,
        updatedAt: _now,
      );

      var systemScale = 1.0;
      late StateSetter setScale;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: StatefulBuilder(
            builder: (context, setState) {
              setScale = setState;
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(systemScale)),
                child: Scaffold(
                  body: FormationColorsScope(
                    controller: c,
                    child: PerformCard(
                      dance: dance,
                      renderer: _renderer,
                      dialect: Dialect.larksRobins,
                      textScale: 1.0,
                      autoSize: true,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      Size titleSize() =>
          tester.getSize(find.byKey(const ValueKey('perform-title')));

      expect(tester.takeException(), isNull);
      final before = titleSize();

      // Enlarge the OS text scale with the viewport dimensions unchanged. A
      // stale cache would keep the old (now too large) converged scale and skip
      // measurement, so the composed text would roughly double and overflow.
      // The fix invalidates the cached scale on a text-scale change and
      // re-measures to the largest scale that still fits, so the rendered
      // title stays about the same height.
      setScale(() => systemScale = 2.0);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final after = titleSize();
      // The re-measured fit keeps the title about the same height. Without the
      // fix the stale converged scale would leave it ~2x larger (and overflow),
      // so a generous 25% tolerance still catches the regression.
      expect(after.height, closeTo(before.height, before.height * 0.25));
    },
  );

  // A dance tall enough that, at the manual large-print floor (scale 1.0), its
  // card far exceeds a smaller-than-fullscreen window — the issue #527 repro.
  Dance tallDance() => Dance(
    id: 'tall',
    title: 'A Dance With Many Figures',
    figures: [
      for (var i = 0; i < 8; i++)
        Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
    ],
    callingNotes:
        'Balance and swing your neighbour, then long lines forward '
        'and back before the ladies chain across the set.',
    status: DanceStatus.active,
    createdAt: _now,
    updatedAt: _now,
  );

  Future<void> pumpAutoSized(
    WidgetTester tester,
    Dance dance,
    Size window,
    FormationColorsController controller,
  ) async {
    await tester.binding.setSurfaceSize(window);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: SafeArea(
            child: FormationColorsScope(
              controller: controller,
              child: PerformCard(
                dance: dance,
                renderer: _renderer,
                dialect: Dialect.larksRobins,
                textScale: 1.0,
                autoSize: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Like [pumpAutoSized] but wraps a [ReduceMotionScope] override and does
  /// *not* settle, so the test can step frame-by-frame through the auto-fit
  /// search (issue #628, F-L3).
  Future<void> pumpAutoSizedWithMotionSetting(
    WidgetTester tester,
    Dance dance,
    Size window,
    FormationColorsController controller, {
    required bool reduceMotion,
  }) async {
    await tester.binding.setSurfaceSize(window);
    final notifier = ValueNotifier<bool>(reduceMotion);
    addTearDown(notifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: ReduceMotionScope(
          notifier: notifier,
          child: Scaffold(
            body: SafeArea(
              child: FormationColorsScope(
                controller: controller,
                child: PerformCard(
                  dance: dance,
                  renderer: _renderer,
                  dialect: Dialect.larksRobins,
                  textScale: 1.0,
                  autoSize: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The [Opacity] that gates the auto-fit search's visibility while it has
  /// not yet converged (see `_FitToHeightState.build`).
  Opacity fitOpacity(WidgetTester tester) => tester.widget<Opacity>(
    find.ancestor(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(Opacity),
    ),
  );

  ScrollPosition scrollPosition(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable).first).position;

  /// The size a figure row's text is actually drawn at: its style's font size
  /// through the paragraph's own text scaler (system scale × in-view scale).
  double figureFontSize(WidgetTester tester) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.textContaining('robins chain').first,
    );
    return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
  }

  /// The app's body text size under [systemScale] — the floor auto-size may
  /// not shrink the figures below.
  double osBodySize(WidgetTester tester, double systemScale) {
    final context = tester.element(find.byType(PerformCard));
    return Theme.of(context).textTheme.bodyLarge!.fontSize! * systemScale;
  }

  for (final systemScale in const [1.0, 3.0]) {
    testWidgets(
      'auto-size never draws the figures below the OS-scaled body size; a '
      'card too tall for that scrolls instead (${systemScale}x text)',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final c = await _controllerWith(null);

        // The issue #527 window: smaller than full screen, too short for the
        // whole tall card at a readable size. The fit used to shrink the card
        // to a fifth of the user's size to avoid scrolling; at accessibility
        // text sizes that drew the figures *smaller* than at the default size.
        await tester.binding.setSurfaceSize(const Size(720, 620));
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(systemScale)),
                child: Scaffold(
                  body: SafeArea(
                    child: FormationColorsScope(
                      controller: c,
                      child: PerformCard(
                        dance: tallDance(),
                        renderer: _renderer,
                        dialect: Dialect.larksRobins,
                        textScale: 1.0,
                        autoSize: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          figureFontSize(tester),
          greaterThanOrEqualTo(osBodySize(tester, systemScale) - 0.01),
        );
        // Below the floor the card scrolls rather than clipping…
        final pos = scrollPosition(tester);
        expect(pos.maxScrollExtent, greaterThan(0.0));
        // …and its last section stays reachable.
        pos.jumpTo(pos.maxScrollExtent);
        await tester.pump();
        expect(
          find.textContaining('robins chain across the set.'),
          findsOneWidget,
        );
      },
    );
  }

  for (final systemScale in const [1.0, 3.0]) {
    testWidgets(
      'at the auto-size floor, figure notes, "not counted", the beats label '
      'and the status banner are not drawn below the OS-scaled body size '
      '(${systemScale}x text)',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final c = await _controllerWith(null);
        // Figure notes, "not counted", the beats label and the status banner
        // are drawn smaller than the figure lines the fit's floor is computed
        // from.
        final dance = Dance(
          id: 'tall-notes',
          title: 'Notes',
          figures: [
            for (var i = 0; i < 8; i++)
              Figure(
                move: 'chain',
                params: {'who': 'role2s', 'beats': 16},
                note: 'Note $i',
              ).withStepMarks(uncounted: i == 7),
          ],
          status: DanceStatus.deprecated,
          createdAt: _now,
          updatedAt: _now,
        );
        await tester.binding.setSurfaceSize(const Size(720, 620));
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(systemScale)),
                child: Scaffold(
                  body: SafeArea(
                    child: FormationColorsScope(
                      controller: c,
                      child: PerformCard(
                        dance: dance,
                        renderer: _renderer,
                        dialect: Dialect.larksRobins,
                        textScale: 1.0,
                        autoSize: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        double drawn(Finder finder) {
          final paragraph = tester.renderObject<RenderParagraph>(finder);
          return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
        }

        final body = osBodySize(tester, systemScale);
        // The card is at the floor: its figure lines are at the OS body size
        // and it scrolls. Without that, the checks below prove nothing.
        expect(scrollPosition(tester).maxScrollExtent, greaterThan(0.0));
        expect(figureFontSize(tester), closeTo(body, 0.5));

        expect(
          drawn(find.text('Note 0')),
          greaterThanOrEqualTo(body - 0.01),
          reason: 'figure note',
        );
        expect(
          drawn(find.text('not counted')),
          greaterThanOrEqualTo(body - 0.01),
          reason: 'not counted',
        );
        expect(
          drawn(find.text('Deprecated')),
          greaterThanOrEqualTo(body - 0.01),
          reason: 'status banner',
        );
        // The beats label keeps its cap, which wins where it is lower.
        final beatsFloor =
            body / systemScale * math.min(systemScale, kBeatsLabelMaxTextScale);
        expect(
          drawn(find.text('16 beats').first),
          greaterThanOrEqualTo(beatsFloor - 0.01),
          reason: 'beats label',
        );
      },
    );
  }

  testWidgets(
    'auto-size never draws a free-text card below the OS-scaled body size',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(420, 220));
      const systemScale = 3.0;
      final long = List.filled(12, 'Waltz break, then announcements').join(' ');
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(systemScale)),
              child: Scaffold(
                body: PerformTextCard(
                  text: long,
                  textScale: 1.0,
                  renderer: _renderer,
                  dialect: Dialect.larksRobins,
                  autoSize: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byKey(const ValueKey('perform-text')),
      );
      final drawn = paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
      final body =
          Theme.of(
            tester.element(find.byType(PerformTextCard)),
          ).textTheme.bodyLarge!.fontSize! *
          systemScale;
      expect(drawn, greaterThanOrEqualTo(body - 0.01));
      // The card's own body is larger than ordinary body text, so its floor
      // sits below it: the card does shrink, just not past the body size.
      expect(drawn, lessThan(body * 1.5));
    },
  );

  testWidgets(
    'auto-size keeps the whole card reachable by scrolling when even the '
    'smallest fit overflows a very short window (never clipped, issue #527)',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final c = await _controllerWith(null);

      // A window too short for even the minimum auto scale. The card must not
      // clip: the SingleChildScrollView fallback keeps every section reachable.
      await pumpAutoSized(tester, tallDance(), const Size(420, 220), c);

      expect(tester.takeException(), isNull);
      final pos = scrollPosition(tester);
      // Content is taller than the viewport, so it is scrollable rather than cut
      // off — "content is never hidden".
      expect(pos.maxScrollExtent, greaterThan(0.0));

      // Scroll to the end and confirm the last section can be revealed.
      pos.jumpTo(pos.maxScrollExtent);
      await tester.pump();
      expect(
        find.textContaining('robins chain across the set.'),
        findsOneWidget,
      );
    },
  );

  // Regression for issue #628 (F-L3): the auto-fit search's multi-frame
  // grow-in (see `_FitToHeightState._measureAndStep`) must honour Reduce
  // motion — hidden while searching, the final size then appearing in one
  // step — matching the pattern #447 established elsewhere (e.g. `Shimmer`).
  testWidgets(
    'auto-size hides the multi-frame grow-in search when Reduce motion is '
    'on, then reveals the final size in one step (issue #628)',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final c = await _controllerWith(null);

      // A window the tall card fits at a scale above the auto-size floor but
      // well below the ceiling, so the search needs several frames to grow
      // and bisect to converge, and a stray visible frame would be caught.
      await pumpAutoSizedWithMotionSetting(
        tester,
        tallDance(),
        const Size(720, 1400),
        c,
        reduceMotion: true,
      );

      var revealed = false;
      var hiddenFrames = 0;
      for (var i = 0; i < 40 && !revealed; i++) {
        await tester.pump();
        final opacity = fitOpacity(tester).opacity;
        if (opacity == 1.0) {
          revealed = true;
        } else {
          expect(opacity, 0.0);
          hiddenFrames++;
        }
      }

      // The search must actually have taken multiple (hidden) frames to
      // converge — otherwise this test would pass vacuously even without the
      // opacity gate (e.g. if the fit converged in a single frame).
      expect(hiddenFrames, greaterThan(1));
      // …and it must actually have converged (not just hit the frame cap) and
      // reveal a correctly-sized, non-overflowing card.
      expect(revealed, isTrue);
      expect(tester.takeException(), isNull);
      expect(scrollPosition(tester).maxScrollExtent, lessThan(1.0));
      expect(
        find.textContaining('robins chain across the set.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'auto-size reveals only its settled size even when Reduce motion is off',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final c = await _controllerWith(null);

      await pumpAutoSizedWithMotionSetting(
        tester,
        tallDance(),
        const Size(720, 1400),
        c,
        reduceMotion: false,
      );

      expect(fitOpacity(tester).opacity, 0.0);
      var hiddenFrames = 0;
      double? revealedScale;
      for (var i = 0; i < 40; i++) {
        await tester.pump();
        if (fitOpacity(tester).opacity == 0) {
          expect(revealedScale, isNull);
          hiddenFrames++;
        } else {
          final scale = MediaQuery.textScalerOf(
            tester.element(find.byKey(const ValueKey('perform-title'))),
          ).scale(1);
          revealedScale ??= scale;
          expect(scale, revealedScale);
        }
      }
      expect(hiddenFrames, greaterThan(1));
      expect(revealedScale, isNotNull);
      expect(tester.takeException(), isNull);
      expect(fitOpacity(tester).opacity, 1.0);
      expect(scrollPosition(tester).maxScrollExtent, lessThan(1.0));
    },
  );

  testWidgets(
    'auto-size becomes visible under Reduce motion even when the search '
    'settles without ever changing the scale (issue #628 follow-up)',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final c = await _controllerWith(null);

      // A window too short for even the minimum auto scale (the #527 "never
      // clipped" repro): the very first measurement overflows at `minScale`
      // (the scale `_scale` already starts at), so `_settle` converges without
      // ever changing `_scale`. Before the fix that meant `setState` was never
      // called on this transition, leaving the content stuck at `Opacity: 0`
      // under Reduce motion forever.
      await pumpAutoSizedWithMotionSetting(
        tester,
        tallDance(),
        const Size(420, 220),
        c,
        reduceMotion: true,
      );

      var revealed = false;
      for (var i = 0; i < 10 && !revealed; i++) {
        await tester.pump();
        if (fitOpacity(tester).opacity == 1.0) revealed = true;
      }

      expect(revealed, isTrue);
      expect(tester.takeException(), isNull);
      // The scrollable fallback still keeps the (unshrinkable) content
      // reachable, exactly as the motion-off #527 test asserts.
      expect(scrollPosition(tester).maxScrollExtent, greaterThan(0.0));
    },
  );

  // Regression for issue #619: a figure note is the only free-text field not
  // routed through renderFreeText, so a canonical role token leaked verbatim
  // into the performed figure row instead of following the active dialect.
  testWidgets(
    'figure note with a role token renders in the active dialect (issue #619)',
    (tester) async {
      final c = await _controllerWith(null);
      final dance = _dance().copyWith(
        figures: [
          Figure(
            move: 'allemande',
            params: {'who': 'role2s', 'travel': 1.0},
            note: 'role2s scoop them up',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: FormationColorsScope(
              controller: c,
              child: PerformCard(
                dance: dance,
                renderer: _renderer,
                dialect: Dialect.larksRobins,
                textScale: 1.0,
              ),
            ),
          ),
        ),
      );

      expect(find.text('robins scoop them up'), findsOneWidget);
      expect(find.text('role2s scoop them up'), findsNothing);
    },
  );

  // Regression for the review comment on #619: `Substitutor` treats `_` as a
  // word character, so a role token immediately touching an emphasis
  // delimiter (`_role2s_`) would not match a naive whole-string substitution.
  // The note must be emphasis-parsed (delimiters stripped) BEFORE dialect
  // substitution, exactly like the custom-figure `mainSpans` path, so
  // substitution never depends on adjacent markup.
  testWidgets(
    'figure note substitutes a role token immediately touching emphasis '
    'markup (issue #619 follow-up)',
    (tester) async {
      final c = await _controllerWith(null);
      final dance = _dance().copyWith(
        figures: [
          Figure(
            move: 'allemande',
            params: {'who': 'role2s', 'travel': 1.0},
            note: '_role2s_ scoop them up',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: FormationColorsScope(
              controller: c,
              child: PerformCard(
                dance: dance,
                renderer: _renderer,
                dialect: Dialect.larksRobins,
                textScale: 1.0,
              ),
            ),
          ),
        ),
      );

      // The rendered (delimiter-stripped) text run must read "robins", never
      // the raw canonical token nor the markup-wrapped original.
      expect(find.textContaining('robins scoop them up'), findsOneWidget);
      expect(find.textContaining('role2s'), findsNothing);
      expect(find.textContaining('_role2s_'), findsNothing);
    },
  );

  for (final status in [
    DanceStatus.deprecated,
    DanceStatus.broken,
    DanceStatus.draft,
    DanceStatus.variation,
  ]) {
    testWidgets('the ${status.name} banner uses the Collection chip glyph and '
        'wraps rather than overflowing at a large Perform size', (
      tester,
    ) async {
      final c = await _controllerWith(null);
      await tester.binding.setSurfaceSize(const Size(360, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: FormationColorsScope(
                controller: c,
                child: PerformCard(
                  dance: Dance(
                    id: 'd1',
                    title: 'Status Dance',
                    status: status,
                    createdAt: _now,
                    updatedAt: _now,
                  ),
                  renderer: _renderer,
                  dialect: Dialect.larksRobins,
                  textScale: 3.0,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: 'no RenderFlex overflow');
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

  group('tune details (meter and key)', () {
    Future<void> pumpCard(
      WidgetTester tester,
      Dance dance, {
      bool canonicalDiscouragedTerms = false,
    }) async {
      final c = await _controllerWith(null);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: CanonicalDiscouragedTermsScope(
              notifier: ValueNotifier<bool>(canonicalDiscouragedTerms),
              child: FormationColorsScope(
                controller: c,
                child: PerformCard(
                  dance: dance,
                  renderer: _renderer,
                  dialect: Dialect.larksRobins,
                  textScale: 1.0,
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('shows the meter and key on one labelled row', (tester) async {
      await pumpCard(
        tester,
        _dance().copyWith(meter: '3/2', musicalKey: 'A minor'),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('perform-tune-details')),
          matching: find.text('Meter: 3/2 · Key: A minor'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows only the meter when no key is set', (tester) async {
      await pumpCard(tester, _dance().copyWith(meter: '6/8'));
      expect(find.text('Meter: 6/8'), findsOneWidget);
      expect(find.textContaining('Key:'), findsNothing);
    });

    testWidgets('has no row when neither is set', (tester) async {
      await pumpCard(tester, _dance());
      expect(find.byKey(const ValueKey('perform-tune-details')), findsNothing);
    });

    testWidgets('an English dance\'s tempo follows the meter and key, and '
        'stands alone without them (#2969)', (tester) async {
      final ecd = _dance().copyWith(form: DanceForm.ecd, tempo: 112);
      await pumpCard(tester, ecd.copyWith(meter: '3/2', musicalKey: 'G'));
      expect(find.text('Meter: 3/2 · Key: G · Tempo: 112 BPM'), findsOneWidget);
      await pumpCard(tester, ecd);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('perform-tune-details')),
          matching: find.text('Tempo: 112 BPM'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders a discouraged term in the typed value canonically', (
      tester,
    ) async {
      await pumpCard(
        tester,
        _dance().copyWith(musicalKey: 'Gypsy'),
        canonicalDiscouragedTerms: true,
      );
      expect(find.text('Key: Shoulder round'), findsOneWidget);
      expect(find.textContaining('Gypsy'), findsNothing);
    });
  });

  group('credits with years', () {
    Future<void> pumpCard(
      WidgetTester tester,
      Dance dance, {
      List<String> authorNames = const [],
      List<String> interpreterNames = const [],
    }) async {
      final c = await _controllerWith(null);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: FormationColorsScope(
              controller: c,
              child: PerformCard(
                dance: dance,
                renderer: _renderer,
                dialect: Dialect.larksRobins,
                textScale: 1.0,
                authorNames: authorNames,
                interpreterNames: interpreterNames,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('shows the authors with the composed year and the '
        'interpreters with the interpreted year', (tester) async {
      await pumpCard(
        tester,
        _dance().copyWith(
          composedOn: PartialDate(1651),
          interpretedOn: PartialDate(1916, 5),
        ),
        authorNames: const ['John Playford'],
        interpreterNames: const ['Cecil Sharp', 'George Butterworth'],
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('perform-authors'))).data,
        'John Playford (1651)',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('perform-interpreters')))
            .data,
        'Interpreted by Cecil Sharp, George Butterworth (1916)',
      );
    });

    testWidgets('has no interpreter line without interpreters or a year', (
      tester,
    ) async {
      await pumpCard(tester, _dance(), authorNames: const ['Pat Shaw']);
      expect(find.text('Pat Shaw'), findsOneWidget);
      expect(find.byKey(const ValueKey('perform-interpreters')), findsNothing);
    });
  });

  group('Barnes reference', () {
    Future<void> pumpCard(
      WidgetTester tester,
      Dance dance, {
      bool canonicalDiscouragedTerms = false,
    }) async {
      final c = await _controllerWith(null);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: CanonicalDiscouragedTermsScope(
              notifier: ValueNotifier<bool>(canonicalDiscouragedTerms),
              child: FormationColorsScope(
                controller: c,
                child: PerformCard(
                  dance: dance,
                  renderer: _renderer,
                  dialect: Dialect.larksRobins,
                  textScale: 1.0,
                ),
              ),
            ),
          ),
        ),
      );
    }

    String? barnesRow(WidgetTester tester) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('perform-barnes-reference')),
            matching: find.byType(Text),
          ),
        )
        .data;

    testWidgets('shows the reference on its own labelled row', (tester) async {
      await pumpCard(
        tester,
        _dance().copyWith(form: DanceForm.ecd, barnesReference: 'BIII p. 92'),
      );
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const ValueKey('perform-barnes-reference')),
                matching: find.byType(Text),
              ),
            )
            .data,
        'Barnes: BIII p. 92',
      );
    });

    testWidgets('trims the typed value', (tester) async {
      await pumpCard(
        tester,
        _dance().copyWith(form: DanceForm.ecd, barnesReference: ' BIII p. 92 '),
      );
      expect(barnesRow(tester), 'Barnes: BIII p. 92');
    });

    for (final canonical in [true, false]) {
      testWidgets('shows the value as typed, with discouraged-term '
          'conversion ${canonical ? 'on' : 'off'}', (tester) async {
        // The maintainer, decision sheet question 18.
        await pumpCard(
          tester,
          _dance().copyWith(
            form: DanceForm.ecd,
            barnesReference: 'B2 p. 9, Ladies of London; Gypsy p. 4',
          ),
          canonicalDiscouragedTerms: canonical,
        );
        expect(
          barnesRow(tester),
          'Barnes: B2 p. 9, Ladies of London; Gypsy p. 4',
        );
      });
    }

    testWidgets('has no row when the reference is blank', (tester) async {
      await pumpCard(
        tester,
        _dance().copyWith(form: DanceForm.ecd, barnesReference: '  '),
      );
      expect(
        find.byKey(const ValueKey('perform-barnes-reference')),
        findsNothing,
      );
    });
  });

  testWidgets('a screen reader hears an English figure in the bars it shows '
      '(pre-release audit finding A2-04)', (tester) async {
    final handle = tester.ensureSemantics();
    final c = await _controllerWith(null);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: FormationColorsScope(
            controller: c,
            child: PerformCard(
              dance: _dance().copyWith(
                form: DanceForm.ecd,
                formation: const Formation(FormationShape.dupleMinor),
                meter: '3/2',
                figures: [
                  Figure(move: 'ecd_set', params: const {'beats': 12}),
                ],
              ),
              renderer: _renderer,
              dialect: Dialect.larksRobins,
              textScale: 1.0,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('4 bars'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'\b4 bars\b')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'\bbeats?\b')), findsNothing);
    handle.dispose();
  });

  // The guard of #2970: a 4/4 dance counted in 2 shows a figure of 8 beats as
  // 4 bars, where its meter alone would make it 2.
  testWidgets('an English dance counted in 2 shows its figures in bars of 2 '
      'beats, and says so beside its meter (#2970)', (tester) async {
    final c = await _controllerWith(null);
    Future<void> pump(Dance dance) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: FormationColorsScope(
              controller: c,
              child: PerformCard(
                dance: dance,
                renderer: _renderer,
                dialect: Dialect.larksRobins,
                textScale: 1.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final dance = _dance().copyWith(
      form: DanceForm.ecd,
      formation: const Formation(FormationShape.dupleMinor),
      meter: '4/4',
      beatsPerBar: 2,
      figures: [
        Figure(move: 'ecd_set', params: const {'beats': 8}),
      ],
    );
    await pump(dance);
    expect(find.text('4 bars'), findsOneWidget);
    expect(find.text('Meter: 4/4 · Counted in 2'), findsOneWidget);

    // With no stated count the meter counts the bars, as before.
    await pump(dance.copyWith(clearBeatsPerBar: true));
    expect(find.text('2 bars'), findsOneWidget);
    expect(find.text('Meter: 4/4'), findsOneWidget);
  });
}
