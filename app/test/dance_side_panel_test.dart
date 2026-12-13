// Settings ▸ Appearance ▸ "Dance details beside the figures" (#2231): with it
// on and a wide enough pane, a dance's page and its editor show the figures in
// one pane and the rest of the dance beside them. Off, or narrow, each is one
// column as before.
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/dance_side_panel_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/theme/app_breakpoints.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/dance_detail_actions.dart';
import 'support/dance_editor_setup.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026);

Future<CompendiumRepositories> _seed() async {
  final repos = openTestRepositories();
  await repos.dances.create(
    Dance(
      id: 'bare',
      title: 'Only figures',
      figures: [
        Figure(move: 'swing', params: const {'beats': 16}),
      ],
      createdAt: _now,
      updatedAt: _now,
    ),
  );
  await repos.dances.create(
    Dance(
      id: 'd1',
      title: 'Beside',
      figures: [
        Figure(move: 'swing', params: const {'beats': 16}),
      ],
      links: [
        DanceLink(
          id: 'l1',
          kind: LinkKind.video,
          url: 'https://v.example',
          label: 'A video',
        ),
      ],
      callingNotes: 'Watch the swing.',
      walkthrough: 'Walk it slowly.',
      createdAt: _now,
      updatedAt: _now,
    ),
  );
  return repos;
}

Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos,
  Widget home, {
  required bool sidePanel,
  required double width,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  final side = ValueNotifier(sidePanel);
  addTearDown(side.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: dialect,
          child: DanceSidePanelScope(notifier: side, child: child!),
        ),
      ),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

bool _focused(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

Finder _inPane(String pane, Finder finder) =>
    find.descendant(of: find.byKey(ValueKey(pane)), matching: finder);

void main() {
  group('dance detail', () {
    for (final width in [1280.0, 1920.0]) {
      testWidgets('on, at ${width.toInt()} px: figures in one pane, the rest '
          'beside them', (tester) async {
        final repos = await _seed();
        await _pump(
          tester,
          repos,
          const DanceDetailScreen(danceId: 'd1'),
          sidePanel: true,
          width: width,
        );
        const figures = 'dance-detail-figures-pane';
        const side = 'dance-detail-side-pane';
        expect(_inPane(figures, find.text('Beside')), findsWidgets);
        expect(_inPane(figures, find.textContaining('swing')), findsWidgets);
        expect(_inPane(side, find.text('Watch the swing.')), findsOneWidget);
        expect(_inPane(side, find.text('Walk it slowly.')), findsOneWidget);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey(side))).dx,
          greaterThan(
            tester.getTopRight(find.byKey(const ValueKey(figures))).dx - 1,
          ),
          reason: 'the details sit to the right of the figures',
        );
      });
    }

    testWidgets('off, the page is one column however wide', (tester) async {
      final repos = await _seed();
      await _pump(
        tester,
        repos,
        const DanceDetailScreen(danceId: 'd1'),
        sidePanel: false,
        width: 1920,
      );
      expect(
        find.byKey(const ValueKey('dance-detail-side-pane')),
        findsNothing,
      );
      expect(find.text('Watch the swing.'), findsOneWidget);
    });

    testWidgets('read-only, a dance with nothing beside its figures stays '
        'one column', (tester) async {
      final repos = await _seed();
      await _pump(
        tester,
        repos,
        const DanceDetailScreen(danceId: 'bare', readOnly: true),
        sidePanel: true,
        width: 1600,
      );
      expect(
        find.byKey(const ValueKey('dance-detail-side-pane')),
        findsNothing,
      );
      expect(find.text('Only figures'), findsWidgets);
    });

    for (final (from, to) in [(1600.0, 900.0), (900.0, 1600.0)]) {
      testWidgets('crossing the cut (${from.toInt()} to ${to.toInt()} px) '
          'keeps an opened Links section open', (tester) async {
        final repos = await _seed();
        await _pump(
          tester,
          repos,
          const DanceDetailScreen(danceId: 'd1'),
          sidePanel: true,
          width: from,
        );
        await expandDanceLinks(tester);
        expect(find.byKey(const ValueKey('link-row-l1')), findsOneWidget);

        await tester.binding.setSurfaceSize(Size(to, 1200));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('dance-links-section')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('link-row-l1')),
          findsOneWidget,
          reason: 'the section moves to the new layout, still open',
        );
      });
    }

    testWidgets('on, a pane narrower than the cut stays one column', (
      tester,
    ) async {
      final repos = await _seed();
      await _pump(
        tester,
        repos,
        const DanceDetailScreen(danceId: 'd1'),
        sidePanel: true,
        width: AppBreakpoints.sidePanel - 1,
      );
      expect(
        find.byKey(const ValueKey('dance-detail-side-pane')),
        findsNothing,
      );
      expect(find.text('Watch the swing.'), findsOneWidget);
    });
  });

  group('the editor', () {
    for (final width in [1280.0, 1920.0]) {
      testWidgets('on, at ${width.toInt()} px: Title above the figures, and '
          'the Details heading over the setup panel, Notes beside them', (
        tester,
      ) async {
        final repos = await _seed();
        await _pump(
          tester,
          repos,
          const DanceEditorScreen(danceId: 'd1'),
          sidePanel: true,
          width: width,
        );
        const figures = 'dance-editor-figures-pane';
        const side = 'dance-editor-side-pane';
        final title = find.byKey(const ValueKey('title-field'));
        expect(_inPane(figures, title), findsOneWidget);
        expect(_inPane(figures, find.text('Figures')), findsOneWidget);
        expect(
          tester.getTopLeft(title).dy,
          lessThan(tester.getTopLeft(find.text('Figures')).dy),
          reason: 'Title sits above the figures',
        );
        expect(_inPane(figures, find.text('Details')), findsNothing);
        expect(_inPane(side, find.text('Details')), findsOneWidget);
        final setup = find.byKey(const ValueKey('setup-tile'));
        expect(_inPane(side, setup), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Details')).dy,
          lessThan(tester.getTopLeft(setup).dy),
          reason: 'the Details heading is over the setup panel',
        );
        expect(
          _inPane(side, find.byKey(const ValueKey('notes-field'))),
          findsOneWidget,
        );
      });
    }

    testWidgets('a new dance opens on Title, Tab goes on through the figures, '
        'and Shift+Tab from Title does not go back into the details', (
      tester,
    ) async {
      final repos = await _seed();
      await _pump(
        tester,
        repos,
        const DanceEditorScreen(),
        sidePanel: true,
        width: 1600,
      );
      bool focusedIn(String pane) {
        final focus = FocusManager.instance.primaryFocus?.context;
        if (focus == null) return false;
        var inPane = false;
        focus.visitAncestorElements((element) {
          if (element.widget.key == ValueKey(pane)) inPane = true;
          return !inPane;
        });
        return inPane;
      }

      final title = find.byKey(const ValueKey('title-field'));
      expect(
        _focused(tester, title),
        isTrue,
        reason: 'a new dance opens on its Title',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        focusedIn('dance-editor-figures-pane'),
        isTrue,
        reason: 'Tab from Title goes on into the figures',
      );

      tester
          .widget<EditableText>(
            find.descendant(of: title, matching: find.byType(EditableText)),
          )
          .focusNode
          .requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(
        focusedIn('dance-editor-side-pane'),
        isFalse,
        reason: 'nothing in the details comes before Title',
      );
    });

    testWidgets('split, a save with the setup panel scrolled out of its pane '
        'still checks it (GAPF-01)', (tester) async {
      final repos = await _seed();
      await tester.binding.setSurfaceSize(const Size(1600, 400));
      await _pump(
        tester,
        repos,
        const DanceEditorScreen(danceId: 'd1'),
        sidePanel: true,
        width: 1600,
      );
      await tester.binding.setSurfaceSize(const Size(1600, 400));
      await tester.pumpAndSettle();
      await openDanceEditorSetup(tester);
      final phrase = find.byKey(const ValueKey('phrase-field'));
      await tester.ensureVisible(phrase);
      await tester.enterText(phrase, 'not a phrase structure !!');
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      // Fold the panel and open More details, and give the notes some length,
      // so there is enough below the panel for the pane to let go of it.
      final setupTile = find.byKey(const ValueKey('setup-tile'));
      final setupHeader = find
          .descendant(of: setupTile, matching: find.byType(ListTile))
          .first;
      await tester.ensureVisible(setupHeader);
      await tester.pumpAndSettle();
      await tester.tap(setupHeader);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('phrase-field')),
        findsNothing,
        reason: 'fixture: the panel folded',
      );
      final sidePane = find
          .descendant(
            of: find.byKey(const ValueKey('dance-editor-side-pane')),
            matching: find.byType(Scrollable),
          )
          .first;
      final more = find.byKey(const ValueKey('more-details-tile'));
      await tester.scrollUntilVisible(more, 200, scrollable: sidePane);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      final notes = find.byKey(const ValueKey('notes-field'));
      await tester.scrollUntilVisible(notes, -200, scrollable: sidePane);
      await tester.pumpAndSettle();
      await tester.enterText(
        notes,
        List.filled(40, 'A line of calling notes.').join('\n'),
      );
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final side = tester.state<ScrollableState>(sidePane);
      side.position.jumpTo(side.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('setup-tile'), skipOffstage: false),
        findsNothing,
        reason: 'fixture: the side pane let go of the setup panel',
      );
      expect(
        find.byKey(const ValueKey('title-field'), skipOffstage: false),
        findsOneWidget,
        reason: 'fixture: Title is still built, in the other pane',
      );

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.textContaining("Couldn't save the dance"), findsNothing);
      final field = tester.widget<TextField>(
        find.descendant(of: phrase, matching: find.byType(TextField)),
      );
      expect(field.decoration?.errorText, isNotNull);
      expect(find.byType(DanceEditorScreen), findsOneWidget);
    });

    testWidgets('split, Next on a new dance\'s Title opens the first figure', (
      tester,
    ) async {
      final repos = await _seed();
      await _pump(
        tester,
        repos,
        const DanceEditorScreen(),
        sidePanel: true,
        width: 1600,
      );
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      final move = find.byKey(const ValueKey('figure-0-move-input'));
      expect(_inPane('dance-editor-figures-pane', move), findsOneWidget);
      expect(_focused(tester, move), isTrue);
    });

    for (final (from, to) in [(1600.0, 900.0), (900.0, 1600.0)]) {
      testWidgets('crossing the cut (${from.toInt()} to ${to.toInt()} px) '
          'keeps the open figure, what is typed in it, and the focus', (
        tester,
      ) async {
        final repos = await _seed();
        await _pump(
          tester,
          repos,
          const DanceEditorScreen(),
          sidePanel: true,
          width: from,
        );
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        final move = find.byKey(const ValueKey('figure-0-move-input'));
        await tester.enterText(move, 'swi');
        await tester.pump();

        await tester.binding.setSurfaceSize(Size(to, 1200));
        await tester.pumpAndSettle();

        expect(move, findsOneWidget, reason: 'the figure stays open');
        expect(
          tester
              .widget<EditableText>(
                find.descendant(of: move, matching: find.byType(EditableText)),
              )
              .controller
              .text,
          'swi',
        );
        expect(_focused(tester, move), isTrue, reason: 'focus stays put');
        expect(
          _focused(tester, find.byKey(const ValueKey('title-field'))),
          isFalse,
        );
      });
    }

    // A section far down its list (Notes, below a long dance's figures) is
    // not among what a new list builds at first: the change of layout must
    // still keep it, its focus, and show it.
    for (final (label, from, to, flip) in [
      ('900 to 1600 px', 900.0, 1600.0, false),
      ('1600 to 900 px', 1600.0, 900.0, false),
      ('the setting on', 1600.0, 1600.0, true),
    ]) {
      testWidgets('crossing the cut ($label) keeps the focus in Notes, far '
          'down a long dance, and shows it', (tester) async {
        final repos = await _seed();
        await repos.dances.create(
          Dance(
            id: 'long',
            title: 'Long',
            figures: [
              for (var i = 0; i < 12; i++)
                Figure(move: 'swing', params: const {'beats': 16}),
            ],
            createdAt: _now,
            updatedAt: _now,
          ),
        );
        await _pump(
          tester,
          repos,
          const DanceEditorScreen(danceId: 'long'),
          sidePanel: !flip,
          width: from,
        );
        await tester.binding.setSurfaceSize(Size(from, 600));
        await tester.pumpAndSettle();
        await openDanceEditorSetup(tester);
        final side = find.byKey(const ValueKey('dance-editor-side-pane'));
        final list = side.evaluate().isNotEmpty
            ? find.descendant(of: side, matching: find.byType(Scrollable)).first
            : find
                  .descendant(
                    of: find.byType(Form),
                    matching: find.byType(Scrollable),
                  )
                  .first;
        final notes = find.byKey(const ValueKey('notes-field'));
        await tester.scrollUntilVisible(notes, 200, scrollable: list);
        await tester.pumpAndSettle();
        await tester.showKeyboard(notes);
        await tester.enterText(notes, 'typed');
        await tester.pump();
        final before = FocusManager.instance.primaryFocus;
        expect(_focused(tester, notes), isTrue);

        if (flip) {
          DanceSidePanelScope.notifierOf(
            tester.element(find.byType(DanceEditorScreen)),
          ).value = true;
        } else {
          await tester.binding.setSurfaceSize(Size(to, 600));
        }
        await tester.pumpAndSettle();

        expect(
          identical(FocusManager.instance.primaryFocus, before),
          isTrue,
          reason: 'Notes keeps its focus',
        );
        expect(notes, findsOneWidget, reason: 'and is on screen');
        final rect = tester.getRect(notes);
        expect(rect.top, lessThan(600));
        expect(rect.bottom, greaterThan(0));
      });
    }

    testWidgets('off, the form is one list', (tester) async {
      final repos = await _seed();
      await _pump(
        tester,
        repos,
        const DanceEditorScreen(danceId: 'd1'),
        sidePanel: false,
        width: 1920,
      );
      expect(
        find.byKey(const ValueKey('dance-editor-side-pane')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('title-field')), findsOneWidget);
    });
  });

  test('the side pane is two fifths of the dance, between 320 and 560 px', () {
    expect(dancePageSidePanelWidth(1000), 400);
    expect(dancePageSidePanelWidth(600), 320);
    expect(dancePageSidePanelWidth(2000), 560);
  });
}
