import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:compendium_app/src/theme/app_theme.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/formation_colors_controller.dart';
import 'package:compendium_app/src/data/formation_colors_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/set_list_color_coding_scope.dart';
import 'package:compendium_app/src/screens/programs_shell.dart';
import 'package:compendium_app/src/theme/set_list_accents.dart';

import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';

final _now = DateTime.utc(2026, 1, 1);

Dance _dance({
  required String id,
  required String title,
  required FormationShape shape,
  bool mixer = false,
}) => Dance(
  id: id,
  title: title,
  authorIds: const [],
  tagIds: const [],
  form: DanceForm.contra,
  formation: Formation(shape),
  status: DanceStatus.active,
  figures: const [],
  customFields: const [],
  hook: '',
  mixer: mixer,
  createdAt: _now,
  updatedAt: _now,
);

/// Pumps the wide split-pane programs shell, optionally wrapping it in a
/// [SetListColorCodingScope] and/or forcing the OS high-contrast flag.
Future<void> _pumpWide(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool? colorCoding,
  bool highContrast = false,
  FormationColorsController? formationColors,
}) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      // The app answers the OS high-contrast flag with its High contrast
      // theme (`highContrastTheme` in main.dart); the flag below is set
      // inside the app, after the theme is chosen, so pass that theme here.
      theme: highContrast ? AppTheme.highContrast : null,

      builder: (context, child) {
        Widget tree = RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(
            notifier: ValueNotifier<Dialect>(Dialect.canonical),
            child: child!,
          ),
        );
        if (formationColors != null) {
          tree = FormationColorsScope(controller: formationColors, child: tree);
        }
        if (colorCoding != null) {
          tree = SetListColorCodingScope(
            notifier: ValueNotifier<bool>(colorCoding),
            child: tree,
          );
        }
        if (highContrast) {
          tree = MediaQuery(
            data: MediaQuery.of(context).copyWith(highContrast: true),
            child: tree,
          );
        }
        return tree;
      },
      home: const ProgramsShell(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _seedProgram(CompendiumRepositories repos) async {
  await repos.dances.create(
    _dance(
      id: 'd1',
      title: 'Chase the Squirrel',
      shape: FormationShape.dupleImproper,
    ),
  );
  await repos.dances.create(
    _dance(id: 'd2', title: 'Big Circle', shape: FormationShape.sicilianCircle),
  );
  await repos.programs.create(
    Program(
      id: 'p1',
      title: 'Barn Dance',
      status: ProgramStatus.draft,
      slots: [
        ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
        ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
      ],
      createdAt: _now,
      updatedAt: _now,
    ),
  );
}

Color? _accentBorderColor(WidgetTester tester, String slotId) {
  final finder = find.byKey(ValueKey('summary-slot-$slotId-accent'));
  if (finder.evaluate().isEmpty) return null;
  final container = tester.widget<Container>(finder);
  final border = (container.decoration as BoxDecoration?)?.border as Border?;
  return border?.left.color;
}

Future<void> _seedProgramWithMixer(CompendiumRepositories repos) async {
  await repos.dances.create(
    _dance(
      id: 'd1',
      title: 'Chase the Squirrel',
      shape: FormationShape.dupleImproper,
    ),
  );
  await repos.dances.create(
    _dance(id: 'd2', title: 'Big Circle', shape: FormationShape.sicilianCircle),
  );
  await repos.dances.create(
    _dance(
      id: 'd3',
      title: 'Mixer Dance',
      shape: FormationShape.dupleImproper,
      mixer: true,
    ),
  );
  await repos.programs.create(
    Program(
      id: 'p2',
      title: 'Mixer Program',
      status: ProgramStatus.draft,
      slots: [
        ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
        ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
        ProgramSlot(id: 's2', position: 2, danceId: 'd3'),
      ],
      createdAt: _now,
      updatedAt: _now,
    ),
  );
}

void main() {
  testWidgets(
    'set-list rows carry the formation-family accent when colour-coding is on',
    (tester) async {
      final repos = openTestRepositories();
      await _seedProgram(repos);
      await _pumpWide(tester, repos, colorCoding: true);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      // Both dance rows carry an accent keyed to their formation family, and
      // the colours differ because the two dances are in different families.
      final d1 = _accentBorderColor(tester, 's0');
      final d2 = _accentBorderColor(tester, 's1');
      expect(d1, isNotNull);
      expect(d2, isNotNull);
      expect(
        d1,
        setListAccentForShape(
          FormationShape.dupleImproper,
          brightPalette: false,
        ),
      );
      expect(
        d2,
        setListAccentForShape(
          FormationShape.sicilianCircle,
          brightPalette: false,
        ),
      );
      expect(d1, isNot(d2));
    },
  );

  testWidgets('disabling colour-coding removes the accent but keeps the '
      'formation text (row readable without colour)', (tester) async {
    final repos = openTestRepositories();
    await _seedProgram(repos);
    await _pumpWide(tester, repos, colorCoding: false);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('summary-slot-s0-accent')), findsNothing);
    expect(find.byKey(const ValueKey('summary-slot-s1-accent')), findsNothing);
    // Formation text is still shown, so the row's type/form is fully readable
    // without any colour.
    expect(find.textContaining('Improper'), findsOneWidget);
    expect(find.textContaining('Sicilian circle'), findsOneWidget);
  });

  testWidgets('semantics expose the formation as text (colour not required)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _seedProgram(repos);
    await _pumpWide(tester, repos, colorCoding: true);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();

    // The row's accessible name includes both the title and the formation, so
    // a screen-reader user gets the type/form without relying on the accent.
    expect(
      find.bySemanticsLabel(RegExp(r'Chase the Squirrel\. Improper')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'Big Circle\. Sicilian circle')),
      findsOneWidget,
    );
  });

  testWidgets('High contrast uses the bright palette', (tester) async {
    final repos = openTestRepositories();
    await _seedProgram(repos);
    await _pumpWide(tester, repos, colorCoding: true, highContrast: true);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();

    final d1 = _accentBorderColor(tester, 's0');
    expect(d1, isNotNull);
    expect(
      d1,
      setListAccentForShape(FormationShape.dupleImproper, brightPalette: true),
    );
    // And it is *not* the light-theme accent.
    expect(
      d1,
      isNot(
        setListAccentForShape(
          FormationShape.dupleImproper,
          brightPalette: false,
        ),
      ),
    );
  });

  testWidgets('mixer-flagged dance gets mixer accent in summary (issue #732)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _seedProgramWithMixer(repos);
    await _pumpWide(tester, repos, colorCoding: true);
    await tester.tap(find.text('Mixer Program'));
    await tester.pumpAndSettle();

    final d3 = _accentBorderColor(tester, 's2'); // mixer-flagged duple improper
    expect(d3, isNotNull);
    expect(
      d3,
      setListAccentForShapeAndMixer(
        FormationShape.dupleImproper,
        true,
        brightPalette: false,
      ),
    );
    // Must not be the plain contra teal.
    expect(
      d3,
      isNot(
        setListAccentForShape(
          FormationShape.dupleImproper,
          brightPalette: false,
        ),
      ),
    );
  });

  testWidgets(
    'mixer row shows Mixer in text and semantics (accessibility, issue #732)',
    (tester) async {
      final repos = openTestRepositories();
      await _seedProgramWithMixer(repos);
      await _pumpWide(tester, repos, colorCoding: true);
      await tester.tap(find.text('Mixer Program'));
      await tester.pumpAndSettle();

      // The word 'Mixer' must appear in the visible row text.
      expect(find.textContaining('Mixer'), findsWidgets);

      // The semantics label for the mixer row must include 'Mixer'.
      expect(
        find.bySemanticsLabel(RegExp(r'Mixer Dance.*Mixer')),
        findsOneWidget,
      );
    },
  );

  group('user formation colours (PRES-12)', () {
    const pink = Color(0xFFE91E63);

    Future<FormationColorsController> controllerWith(
      CompendiumRepositories repos,
      Map<FormationShape, Color> colors,
    ) async {
      await repos.ensureMigrated();
      final controller = FormationColorsController(repos.settings);
      await controller.load();
      for (final e in colors.entries) {
        await controller.setColor(e.key, e.value);
      }
      return controller;
    }

    testWidgets('a coloured shape wins over the family tint, an uncoloured '
        'one keeps it, and the mixer accent still wins', (tester) async {
      final repos = openTestRepositories();
      await _seedProgramWithMixer(repos);
      final c = await controllerWith(repos, {
        FormationShape.dupleImproper: pink,
      });
      await _pumpWide(tester, repos, colorCoding: true, formationColors: c);
      await tester.tap(find.text('Mixer Program'));
      await tester.pumpAndSettle();

      expect(_accentBorderColor(tester, 's0'), pink);
      expect(
        _accentBorderColor(tester, 's1'),
        setListAccentForShape(
          FormationShape.sicilianCircle,
          brightPalette: false,
        ),
      );
      // s2 is a mixer-flagged duple improper: the shape is coloured, but the
      // mixer accent is a safety cue and stays.
      expect(
        _accentBorderColor(tester, 's2'),
        setListAccent(FormationFamily.mixer, brightPalette: false),
      );
    });

    testWidgets('a coloured shape is honoured under high contrast too', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _seedProgram(repos);
      final c = await controllerWith(repos, {
        FormationShape.dupleImproper: pink,
      });
      await _pumpWide(
        tester,
        repos,
        colorCoding: true,
        highContrast: true,
        formationColors: c,
      );
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      expect(_accentBorderColor(tester, 's0'), pink);
    });

    testWidgets('colour-coding off shows no accent even for a coloured shape', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _seedProgram(repos);
      final c = await controllerWith(repos, {
        FormationShape.dupleImproper: pink,
      });
      await _pumpWide(tester, repos, colorCoding: false, formationColors: c);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      expect(_accentBorderColor(tester, 's0'), isNull);
    });
  });
}
