import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/show_custom_figures_scope.dart';
import 'package:compendium_app/src/data/show_glossary_scope.dart';
import 'package:compendium_app/src/screens/glossary/compound_editor_screen.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// The editor for the user's own compound figures (#709).
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final created = DateTime.utc(2026, 10, 14, 9);

  UserGlossaryEntry twoPullBys({
    List<CompoundParam> params = const [
      CompoundParam(key: 'hand', kind: ParamKind.handedness),
    ],
    List<CompoundSlotBinding> bindings = const [
      CompoundSlotBinding(figureIndex: 0, slotKey: 'hand', paramKey: 'hand'),
      CompoundSlotBinding(
        figureIndex: 1,
        slotKey: 'hand',
        paramKey: 'hand',
        source: CompoundBindingSource.opposite,
      ),
    ],
  }) {
    Figure pullBy() => Figure(
      move: 'pull_by',
      params: const {'who': 'neighbors', 'hand': 'right', 'beats': 2},
    );
    return UserGlossaryEntry(
      id: 'pb2',
      kindName: UserGlossaryEntryKind.compound.name,
      name: 'two pull bys',
      definition: 'Pull by, then pull by back.',
      description: 'Two pull-bys, alternating hands.',
      payload: CompoundDefinition(
        params: params,
        figures: [pullBy(), pullBy()],
        bindings: bindings,
      ).toJson(),
      createdAt: created,
    );
  }

  Future<CompendiumRepositories> pump(
    WidgetTester tester, {
    UserGlossaryEntry? initial,
    List<UserGlossaryEntry> stored = const [],
    bool glossary = false,
    bool custom = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    for (final e in stored) {
      await tester.runAsync(() => repos.userGlossary.upsert(e));
    }
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    final showGlossary = ValueNotifier<bool>(glossary);
    final showCustom = ValueNotifier<bool>(custom);
    addTearDown(dialect.dispose);
    addTearDown(showGlossary.dispose);
    addTearDown(showCustom.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(
            notifier: dialect,
            child: ShowGlossaryScope(
              notifier: showGlossary,
              child: ShowCustomFiguresScope(
                notifier: showCustom,
                child: child!,
              ),
            ),
          ),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<UserGlossaryEntry>(
                    builder: (_) => CompoundEditorScreen(initial: initial),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    return repos;
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('compound-editor-save')));
    await tester.pumpAndSettle();
  }

  group('a new figure (#1023)', () {
    UserGlossaryEntry zoom({
      String template = '{who} zoom [{style}]',
      Object? whoDefault = 'role1s',
    }) => UserGlossaryEntry(
      id: 'zoom-id',
      kindName: UserGlossaryEntryKind.customFigure.name,
      name: 'zoom',
      definition: 'A zoom.',
      description: 'Fast.',
      payload: {
        'form': 'contra',
        'template': template,
        'defaultBeats': 6,
        'params': [
          {'key': 'who', 'kind': 'dancerSet', 'default': ?whoDefault},
          {
            'key': 'style',
            'kind': 'choice',
            'choices': [
              {'id': 'abc12345', 'label': 'fast'},
            ],
          },
        ],
      },
      createdAt: created,
    );

    Future<void> fillRequired(WidgetTester tester) async {
      await tester.enterText(
        find.byKey(const ValueKey('compound-name')),
        'zoomies',
      );
      await tester.enterText(
        find.byKey(const ValueKey('compound-definition')),
        'A zoom.',
      );
      await tester.enterText(
        find.byKey(const ValueKey('compound-description')),
        'Larks zoom.',
      );
    }

    Future<void> chooseNewFigure(WidgetTester tester) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('glossary-entry-kind')),
          matching: find.text('New figure'),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> addParam(WidgetTester tester, int index, String key) async {
      await tester.tap(find.byKey(const ValueKey('compound-add-param')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(ValueKey('compound-param-$index-name')),
        key,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('is saved with its kind, its choices under stable ids, and '
        'its wording canonical', (tester) async {
      final repos = await pump(tester);
      await fillRequired(tester);
      await chooseNewFigure(tester);
      await addParam(tester, 0, 'style');
      await tester.tap(find.byKey(const ValueKey('compound-param-0-kind')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('option').last);
      await tester.pumpAndSettle();
      for (final (i, label) in ['fast', 'slow'].indexed) {
        await tester.tap(
          find.byKey(const ValueKey('user-figure-param-0-add-choice')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(ValueKey('user-figure-param-0-choice-$i')),
          label,
        );
      }
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-wording')),
        'Larks {move} {style}',
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Reads as: larks zoomies'),
        findsOneWidget,
        reason: 'no default style: its slot reads as nothing',
      );
      await save(tester);

      final saved = (await tester.runAsync(repos.userGlossary.listAll))!.single;
      expect(saved.kind, UserGlossaryEntryKind.customFigure);
      expect(saved.description, 'role1s zoom.');
      final figure = decodeUserFigureDefinition(saved.payload)!;
      expect(figure.template, 'role1s {move} {style}');
      expect(figure.defaultBeats, 8);
      final choices = figure.param('style')!.choices;
      expect([for (final c in choices) c.label], ['fast', 'slow']);
      expect([
        for (final c in choices) c.id,
      ], everyElement(matches(RegExp(r'^[a-z0-9]{8}$'))));
    });

    testWidgets('refuses wording that uses a slot it does not have', (
      tester,
    ) async {
      final repos = await pump(tester);
      await fillRequired(tester);
      await chooseNewFigure(tester);
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-wording')),
        '{move} {hand}',
      );
      await save(tester);
      expect(
        find.text(
          "The wording uses {hand}, which isn't one of this figure's "
          'parameters.',
        ),
        findsOneWidget,
      );
      expect(await tester.runAsync(repos.userGlossary.listAll), isEmpty);
    });

    group('its wording for saying how another figure is danced (#2996)', () {
      const open = ValueKey('gerund-open-figure');
      const field = ValueKey('gerund-field-figure');
      const line = ValueKey('gerund-line-figure');

      UserGlossaryEntry worded(Object gerund) {
        final entry = zoom();
        return entry.copyWith(
          payload: {
            ...entry.payload! as Map<String, Object?>,
            'gerundTemplate': gerund,
          },
        );
      }

      Future<UserFigureDefinition> stored(
        WidgetTester tester,
        CompendiumRepositories repos,
      ) async => decodeUserFigureDefinition(
        (await tester.runAsync(repos.userGlossary.listAll))!.single.payload,
      )!;

      testWidgets('starts empty beside today\'s reading, and is saved in '
          'canonical words', (tester) async {
        final repos = await pump(tester, stored: [zoom()], initial: zoom());
        expect(
          tester.widget<Text>(find.byKey(line)).data,
          'After another figure: partner swing, larks zoom',
        );
        expect(find.byKey(field), findsNothing);
        await tester.tap(find.byKey(open));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(field), 'larks zooming');
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(line)).data,
          'After another figure: partner swing, larks zooming',
        );
        await save(tester);
        expect((await stored(tester, repos)).gerundTemplate, 'role1s zooming');
      });

      testWidgets('left empty, or removed, stores nothing', (tester) async {
        final entry = worded('{who} zooming');
        final repos = await pump(tester, stored: [entry], initial: entry);
        expect(
          tester.widget<TextField>(find.byKey(field)).controller!.text,
          '{who} zooming',
        );
        await tester.tap(find.byKey(const ValueKey('gerund-remove-figure')));
        await tester.pumpAndSettle();
        expect(find.byKey(field), findsNothing);
        await save(tester);
        final saved = (await tester.runAsync(
          repos.userGlossary.listAll,
        ))!.single;
        expect(saved.payload, isNot(contains('gerundTemplate')));
      });

      testWidgets('a slot the figure lacks, or wording that can\'t be read, '
          'stops Save', (tester) async {
        final repos = await pump(tester, stored: [zoom()], initial: zoom());
        await tester.tap(find.byKey(open));
        await tester.pumpAndSettle();
        for (final bad in ['{hand} zooming', '{who']) {
          await tester.enterText(find.byKey(field), bad);
          await tester.pumpAndSettle();
          await save(tester);
          expect(
            find.textContaining('After another figure: '),
            findsNWidgets(2),
            reason: 'the live line and the error for "$bad"',
          );
          expect((await stored(tester, repos)).gerundTemplate, isNull);
        }
      });

      testWidgets('one whose stored words pass the limit stops Save', (
        tester,
      ) async {
        final repos = await pump(tester, stored: [zoom()], initial: zoom());
        await tester.tap(find.byKey(open));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(field), '${'larks ' * 80}end');
        await tester.pumpAndSettle();
        await save(tester);
        expect((await stored(tester, repos)).gerundTemplate, isNull);
        expect(find.byKey(field), findsOneWidget);
      });

      testWidgets('its field opened and closed is no change', (tester) async {
        await pump(tester, stored: [zoom()], initial: zoom());
        await tester.tap(find.byKey(open));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('gerund-remove-figure')));
        await tester.pumpAndSettle();
        expect(find.byKey(field), findsNothing);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byKey(const ValueKey('open')), findsOneWidget);
      });

      testWidgets('one a newer version wrote is kept', (tester) async {
        final entry = worded(const {'v': 2});
        final repos = await pump(tester, stored: [entry], initial: entry);
        await tester.enterText(
          find.byKey(const ValueKey('user-figure-wording')),
          '{who} zoom off [{style}]',
        );
        await save(tester);
        final saved = (await tester.runAsync(
          repos.userGlossary.listAll,
        ))!.single;
        final payload = saved.payload! as Map<String, Object?>;
        expect(payload['gerundTemplate'], {'v': 2});
        expect(payload['template'], '{who} zoom off [{style}]');
      });
    });

    testWidgets('a parameter the wording leaves out asks first', (
      tester,
    ) async {
      final repos = await pump(tester);
      await fillRequired(tester);
      await chooseNewFigure(tester);
      await addParam(tester, 0, 'who');
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-wording')),
        '{move}',
      );
      await save(tester);
      expect(
        find.text('Not in the wording, so choosing them changes nothing: who.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('compound-unused-save')));
      await tester.pumpAndSettle();
      expect(await tester.runAsync(repos.userGlossary.listAll), hasLength(1));
    });

    Future<void> choose(WidgetTester tester, Key field, String item) async {
      await tester.tap(find.byKey(field));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item).last);
      await tester.pumpAndSettle();
    }

    testWidgets('changing a parameter\'s kind drops its default: a choice\'s '
        'id is never kept as text', (tester) async {
      final repos = await pump(tester);
      await fillRequired(tester);
      await chooseNewFigure(tester);
      await addParam(tester, 0, 'style');
      await choose(tester, const ValueKey('compound-param-0-kind'), 'option');
      await tester.tap(
        find.byKey(const ValueKey('user-figure-param-0-add-choice')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-param-0-choice-0')),
        'fast',
      );
      await tester.pumpAndSettle();
      await choose(
        tester,
        const ValueKey('user-figure-param-0-default-style'),
        'fast',
      );
      await choose(tester, const ValueKey('compound-param-0-kind'), 'text');
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-wording')),
        '{move} {style}',
      );
      await save(tester);
      final figure = decodeUserFigureDefinition(
        (await tester.runAsync(repos.userGlossary.listAll))!.single.payload,
      )!;
      expect(figure.param('style')!.kind, ParamKind.text);
      expect(figure.param('style')!.defaultValue, isNull);
    });

    testWidgets('a default is chosen from its values, and a line break in the '
        'wording reads as a space', (tester) async {
      final repos = await pump(tester);
      await fillRequired(tester);
      await chooseNewFigure(tester);
      await addParam(tester, 0, 'n');
      await choose(tester, const ValueKey('compound-param-0-kind'), 'places');
      await choose(
        tester,
        const ValueKey('user-figure-param-0-default-n'),
        '3',
      );
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-wording')),
        '{move}\n{n}',
      );
      await save(tester);
      final figure = decodeUserFigureDefinition(
        (await tester.runAsync(repos.userGlossary.listAll))!.single.payload,
      )!;
      expect(figure.param('n')!.defaultValue, 3);
      expect(figure.template, '{move} {n}');
    });

    testWidgets('a combination offers a number parameter: starburst\'s '
        'travel is one (taxonomy v39)', (tester) async {
      await pump(tester, initial: twoPullBys());
      await tester.tap(find.byKey(const ValueKey('compound-param-0-kind')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('number'),
        ),
        findsWidgets,
      );
    });

    testWidgets('an English combination is checked against English figures', (
      tester,
    ) async {
      final entry = UserGlossaryEntry(
        id: 'sl2',
        kindName: UserGlossaryEntryKind.compound.name,
        name: 'set and link twice',
        definition: 'Set and link, then again.',
        description: '',
        payload: CompoundDefinition(
          params: const [],
          figures: [
            Figure(move: 'ecd_set_and_link', params: const {'beats': 4}),
            Figure(move: 'ecd_set_and_link', params: const {'beats': 4}),
          ],
          bindings: const [],
          form: DanceForm.ecd.name,
        ).toJson(),
        createdAt: created,
      );
      final repos = await pump(tester, initial: entry);
      // Its steps read as English figures, not as moves it doesn't know.
      expect(find.textContaining('set and link'), findsWidgets);
      await save(tester);
      expect(find.byType(CompoundEditorScreen), findsNothing);
      final saved = (await tester.runAsync(
        () => repos.userGlossary.getById('sl2'),
      ))!;
      final figures = (saved.payload! as Map)['figures'] as List;
      expect(figures.map((f) => (f as Map)['move']), [
        'ecd_set_and_link',
        'ecd_set_and_link',
      ]);
    });

    testWidgets('English figures left after a change to Contra are named as '
        'such', (tester) async {
      final entry = UserGlossaryEntry(
        id: 'sl2',
        kindName: UserGlossaryEntryKind.compound.name,
        name: 'set and link twice',
        definition: 'Set and link, then again.',
        description: '',
        payload: CompoundDefinition(
          params: const [],
          figures: [
            Figure(move: 'ecd_set_and_link', params: const {'beats': 4}),
            Figure(move: 'ecd_set_and_link', params: const {'beats': 4}),
          ],
          bindings: const [],
          form: DanceForm.ecd.name,
        ).toJson(),
        createdAt: created,
      );
      await pump(tester, initial: entry);
      await choose(tester, const ValueKey('glossary-entry-form'), 'Contra');
      await save(tester);
      expect(find.byType(CompoundEditorScreen), findsOneWidget);
      expect(
        find.text(
          '2 figures are from English (ECD), not Contra. Change the dance '
          'type back, or remove them.',
        ),
        findsOneWidget,
      );
      expect(
        find.text("One of the figures isn't complete or valid yet."),
        findsNothing,
      );
    });

    testWidgets('a combination keeps the dance form chosen for it', (
      tester,
    ) async {
      final repos = await pump(tester, initial: twoPullBys());
      await choose(tester, const ValueKey('glossary-entry-form'), 'Square');
      await save(tester);
      final saved = (await tester.runAsync(
        () => repos.userGlossary.getById('pb2'),
      ))!;
      expect((saved.payload! as Map)['form'], 'square');
    });

    testWidgets('an edit keeps its kind and a renamed choice\'s id', (
      tester,
    ) async {
      final repos = await pump(tester, initial: zoom());
      expect(
        find.byKey(const ValueKey('glossary-entry-kind')),
        findsNothing,
        reason: 'a stored entry keeps its kind',
      );
      expect(find.text('Reads as: larks zoom'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-param-1-choice-0')),
        'quick',
      );
      await save(tester);
      final saved = (await tester.runAsync(
        () => repos.userGlossary.getById('zoom-id'),
      ))!;
      expect(saved.kind, UserGlossaryEntryKind.customFigure);
      final choice = decodeUserFigureDefinition(
        saved.payload,
      )!.param('style')!.choices.single;
      expect((choice.id, choice.label), ('abc12345', 'quick'));
    });

    testWidgets('a stored condition shows in words and saves back by '
        'meaning', (tester) async {
      const template =
          "[{?if style is 'abc12345' and who is 'role1s'}role1s zoom fast"
          '{?else}{who} zoom]';
      final repos = await pump(tester, initial: zoom(template: template));
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('user-figure-wording')),
            )
            .controller!
            .text,
        '[if style is fast and who is larks then larks zoom fast else '
        '{who} zoom]',
      );
      expect(
        find.byKey(const ValueKey('user-figure-wording-error')),
        findsNothing,
      );
      // No default style: the else wording.
      expect(find.text('Reads as: larks zoom'), findsOneWidget);
      await save(tester);
      final saved = (await tester.runAsync(
        () => repos.userGlossary.getById('zoom-id'),
      ))!;
      expect(decodeUserFigureDefinition(saved.payload)!.template, template);
    });

    group('an English figure\'s wording (#2294)', () {
      UserGlossaryEntry english(String template) => UserGlossaryEntry(
        id: 'zoom-id',
        kindName: UserGlossaryEntryKind.customFigure.name,
        name: 'zoom',
        definition: 'A zoom.',
        description: 'Fast.',
        payload: {
          'form': 'ecd',
          'template': template,
          'defaultBeats': 8,
          'params': [
            {'key': 'who', 'kind': 'dancerSet'},
          ],
        },
        createdAt: created,
      );

      testWidgets('may test a group only English has, and saves unchanged', (
        tester,
      ) async {
        const template = "[{?if who is 'ends'}the ends zoom{?else}{who} zoom]";
        final repos = await pump(tester, initial: english(template));
        expect(
          find.byKey(const ValueKey('user-figure-wording-error')),
          findsNothing,
        );
        await save(tester);
        final saved = (await tester.runAsync(
          () => repos.userGlossary.getById('zoom-id'),
        ))!;
        final figure = decodeUserFigureDefinition(saved.payload)!;
        expect(figure.template, template);
        expect(figure.form, 'ecd');
      });

      testWidgets('may not test a group only contra has', (tester) async {
        final repos = await pump(
          tester,
          initial: english(
            "[{?if who is 'thirdCorners'}the third corners zoom"
            '{?else}{who} zoom]',
          ),
        );
        expect(
          find.byKey(const ValueKey('user-figure-wording-error')),
          findsOneWidget,
        );
        await save(tester);
        expect(await tester.runAsync(repos.userGlossary.listAll), isEmpty);
      });
    });

    testWidgets('renaming a choice a condition tests shows the wording in '
        'the new label, and keeps what it tests', (tester) async {
      const template =
          "[{?if style is 'abc12345'}{who} zoom fast{?else}{who} zoom]";
      final repos = await pump(tester, initial: zoom(template: template));
      Finder wording() => find.byKey(const ValueKey('user-figure-wording'));
      String text() => tester.widget<TextField>(wording()).controller!.text;
      expect(text(), '[if style is fast then {who} zoom fast else {who} zoom]');
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-param-1-choice-0')),
        'quick',
      );
      await tester.pumpAndSettle();
      expect(
        text(),
        '[if style is quick then {who} zoom fast else {who} zoom]',
      );
      // An edit after the rename reads in the new label.
      await tester.enterText(
        wording(),
        '[if style is quick then {who} zoom quick else {who} zoom]',
      );
      await tester.pumpAndSettle();
      await save(tester);
      final saved = (await tester.runAsync(
        () => repos.userGlossary.getById('zoom-id'),
      ))!;
      expect(
        decodeUserFigureDefinition(saved.payload)!.template,
        "[{?if style is 'abc12345'}{who} zoom quick{?else}{who} zoom]",
      );
    });

    testWidgets('a wording saved before conditions whose brackets start '
        'with "if" saves untouched', (tester) async {
      const legacy = '[if needed, ]{who} zoom [{style}]';
      final repos = await pump(tester, initial: zoom(template: legacy));
      expect(
        find.byKey(const ValueKey('user-figure-wording-error')),
        findsNothing,
      );
      await tester.enterText(
        find.byKey(const ValueKey('compound-description')),
        'Faster.',
      );
      await save(tester);
      final saved = (await tester.runAsync(
        () => repos.userGlossary.getById('zoom-id'),
      ))!;
      expect(decodeUserFigureDefinition(saved.payload)!.template, legacy);
    });

    testWidgets('a mistake in a condition is explained under the wording, '
        'and stops the save with the same words', (tester) async {
      final repos = await pump(tester, initial: zoom());
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-wording')),
        '[if style is fats then {who} zoom fast else {who} zoom]',
      );
      await tester.pumpAndSettle();
      const expected =
          '"fats" isn\'t one of the values style can have. Did you mean '
          '"fast"? style can be: fast.';
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('user-figure-wording-error')),
            )
            .data,
        expected,
      );
      expect(
        find.text('Finish the wording to see how it reads.'),
        findsOneWidget,
      );
      await save(tester);
      expect(find.byType(CompoundEditorScreen), findsOneWidget);
      expect(find.textContaining(expected), findsNWidgets(2));
      expect(
        await tester.runAsync(repos.userGlossary.listAll),
        isEmpty,
        reason: 'not saved',
      );
    });

    testWidgets('a figure stored with a parameter named a reserved word opens '
        'to be repaired, and saves once renamed', (tester) async {
      final broken = UserGlossaryEntry(
        id: 'broken-id',
        kindName: UserGlossaryEntryKind.customFigure.name,
        name: 'zoom',
        definition: 'A zoom.',
        description: 'Fast.',
        payload: const {
          'form': 'contra',
          'template': '{move}[ {is}]',
          'defaultBeats': 6,
          'params': [
            {'key': 'is', 'kind': 'flag', 'label': 'fast'},
          ],
        },
        createdAt: created,
      );
      expect(decodeUserFigureDefinition(broken.payload), isNull);
      final repos = await pump(tester, initial: broken);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('compound-param-0-name')),
            )
            .controller!
            .text,
        'is',
      );
      await tester.enterText(
        find.byKey(const ValueKey('compound-param-0-name')),
        'quick',
      );
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-wording')),
        '{move}[if quick then  fast]',
      );
      await tester.pumpAndSettle();
      await save(tester);
      final saved = (await tester.runAsync(
        () => repos.userGlossary.getById('broken-id'),
      ))!;
      final repaired = decodeUserFigureDefinition(saved.payload)!;
      expect(repaired.params.single.key, 'quick');
      expect(repaired.template, '{move}[{?if quick} fast]');
    });

    testWidgets('a parameter may not be named a word conditions use', (
      tester,
    ) async {
      final repos = await pump(tester);
      await fillRequired(tester);
      await chooseNewFigure(tester);
      await addParam(tester, 0, 'if');
      await tester.enterText(
        find.byKey(const ValueKey('user-figure-wording')),
        '{move} {if}',
      );
      await save(tester);
      // Said once in Save's list, and under the name's own row.
      for (final where in [
        'compound-editor-errors',
        'compound-param-0-name-error',
      ]) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey(where)),
            matching: find.textContaining('if, then, else, not, and, or, is'),
          ),
          findsOneWidget,
          reason: where,
        );
      }
      expect(await tester.runAsync(repos.userGlossary.listAll), isEmpty);
    });
  });

  testWidgets('a refused Save keeps the focus where it was, so what is typed '
      'next goes there, not into another field', (tester) async {
    await pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('glossary-entry-kind')),
        matching: find.text('New figure'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('compound-add-param')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('compound-param-0-name')),
      'who',
    );
    final wording = find.byKey(const ValueKey('user-figure-wording'));
    await tester.enterText(wording, '{move} {who}');
    await tester.pumpAndSettle();
    // Refused: no name, no definition.
    await save(tester);
    expect(
      find.byKey(const ValueKey('compound-editor-errors')),
      findsOneWidget,
    );
    TextField field(Finder f) => tester.widget<TextField>(f);
    bool focused(Finder f) => tester
        .widget<EditableText>(
          find.descendant(of: f, matching: find.byType(EditableText)),
        )
        .focusNode
        .hasFocus;
    expect(focused(wording), isTrue);

    // The next edit clears the reasons, and the focus still stays.
    tester.testTextInput.enterText('{move} {who} x');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('compound-editor-errors')), findsNothing);
    expect(field(wording).controller!.text, '{move} {who} x');
    expect(
      field(
        find.byKey(const ValueKey('compound-param-0-name')),
      ).controller!.text,
      'who',
    );
    expect(focused(wording), isTrue);
    tester.testTextInput.enterText('{move} {who} xy');
    await tester.pumpAndSettle();
    expect(field(wording).controller!.text, '{move} {who} xy');
  });

  group('a new figure\'s parameter name it can\'t be saved with', () {
    const rule =
        "Start each parameter's name with a letter, use only letters, digits "
        'and _, and give each a different name.';

    Future<void> openWithNames(WidgetTester tester) async {
      await pump(tester);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('glossary-entry-kind')),
          matching: find.text('New figure'),
        ),
      );
      await tester.pumpAndSettle();
      for (final (i, name) in ['center', 'center hand'].indexed) {
        await tester.tap(find.byKey(const ValueKey('compound-add-param')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(ValueKey('compound-param-$i-name')),
          name,
        );
        await tester.pumpAndSettle();
      }
    }

    Finder messageUnder(int index) =>
        find.byKey(ValueKey('compound-param-$index-name-error'));

    InputDecoration decorationOf(WidgetTester tester, int index) => tester
        .widget<TextField>(find.byKey(ValueKey('compound-param-$index-name')))
        .decoration!;

    Future<void> leaveTheField(WidgetTester tester) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
    }

    testWidgets('is explained under its row once its field is left, before '
        'Save', (tester) async {
      final semantics = tester.ensureSemantics();
      await openWithNames(tester);
      // Still being typed: nothing yet.
      expect(messageUnder(1), findsNothing);
      expect(decorationOf(tester, 1).error, isNull);

      await leaveTheField(tester);
      expect(messageUnder(0), findsNothing);
      expect(decorationOf(tester, 0).error, isNull);
      expect(
        find.descendant(
          of: messageUnder(1),
          matching: find.textContaining(rule),
        ),
        findsOneWidget,
      );
      expect(decorationOf(tester, 1).error, isNotNull, reason: 'marked red');
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('compound-param-1-name')))
            .hint,
        startsWith(rule),
        reason: 'a screen reader hears why with the field',
      );
      semantics.dispose();

      await tester.enterText(
        find.byKey(const ValueKey('compound-param-1-name')),
        'centerHand',
      );
      await leaveTheField(tester);
      expect(messageUnder(1), findsNothing);
      expect(decorationOf(tester, 1).error, isNull);
    });

    testWidgets('a valid name typed through a reserved one ("is" on the way '
        'to "isolated") says nothing while it is typed', (tester) async {
      await openWithNames(tester);
      final field = find.byKey(const ValueKey('compound-param-1-name'));
      Future<void> typeEach(List<String> steps) async {
        for (final typed in steps) {
          await tester.enterText(field, typed);
          await tester.pumpAndSettle();
          expect(messageUnder(1), findsNothing, reason: typed);
          expect(decorationOf(tester, 1).error, isNull, reason: typed);
        }
      }

      await typeEach(['i', 'is']);
      // Left at "is", it is said: the name is one it can't be saved with.
      await leaveTheField(tester);
      expect(messageUnder(1), findsOneWidget);
      await typeEach(['iso', 'isolated']);
      await leaveTheField(tester);
      expect(messageUnder(1), findsNothing);
    });

    testWidgets('a refused Save says it under the row while its field still '
        'has the focus', (tester) async {
      await openWithNames(tester);
      expect(messageUnder(1), findsNothing, reason: 'still being typed');
      await tester.tap(find.byKey(const ValueKey('compound-editor-save')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const ValueKey('compound-param-1-name')),
                matching: find.byType(EditableText),
              ),
            )
            .focusNode
            .hasFocus,
        isTrue,
        reason: 'Save leaves the focus where it was',
      );
      expect(messageUnder(1), findsOneWidget);
    });

    testWidgets('its whole rule is shown at a phone\'s width', (tester) async {
      await openWithNames(tester);
      await tester.binding.setSurfaceSize(const Size(360, 2400));
      await leaveTheField(tester);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: messageUnder(1), matching: find.byType(RichText)),
      );
      expect(paragraph.text.toPlainText(), startsWith(rule));
      expect(paragraph.text.toPlainText(), endsWith('or, is.'));
      expect(paragraph.didExceedMaxLines, isFalse);
      // Given all the height its lines take, so none is clipped.
      expect(
        paragraph.size.height,
        greaterThanOrEqualTo(
          paragraph.getMinIntrinsicHeight(paragraph.size.width),
        ),
      );
      expect(paragraph.size.width, lessThanOrEqualTo(360));
    });

    testWidgets('is not offered as a slot or a name a condition can test', (
      tester,
    ) async {
      await openWithNames(tester);
      expect(
        find.text('You can use: {move}, {beats}, {center}, {otherCenter}'),
        findsOneWidget,
      );
      expect(
        find.text('A condition can test: beats, center, move, otherCenter'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a name and a definition are required', (tester) async {
    final repos = await pump(tester);
    await save(tester);
    expect(
      find.text('Give the figure a name and a definition.'),
      findsOneWidget,
    );
    expect(find.text('Required'), findsNWidgets(2));
    expect(await tester.runAsync(repos.userGlossary.listAll), isEmpty);
  });

  testWidgets('More details is optional: a figure saves without it', (
    tester,
  ) async {
    final repos = await pump(tester, initial: twoPullBys());
    expect(find.text('More details'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('compound-name')),
      'zoomies',
    );
    await tester.enterText(
      find.byKey(const ValueKey('compound-definition')),
      'A zoom.',
    );
    await tester.enterText(
      find.byKey(const ValueKey('compound-description')),
      '',
    );
    await save(tester);
    final saved = (await tester.runAsync(repos.userGlossary.listAll))!.single;
    expect(saved.name, 'zoomies');
    expect(saved.description, isEmpty);
  });

  testWidgets('a name taken by a term the hidden Glossary lists points to '
      'Show glossary, not to a figure', (tester) async {
    final repos = await pump(
      tester,
      custom: true,
      initial: twoPullBys(),
      stored: [
        UserGlossaryEntry(
          id: 'term-1',
          kindName: UserGlossaryEntryKind.term.name,
          name: 'zesty corners',
          definition: 'A word.',
          description: '',
          createdAt: created,
        ),
      ],
    );
    await tester.enterText(
      find.byKey(const ValueKey('compound-name')),
      'zesty corners',
    );
    await save(tester);
    expect(find.textContaining('one of your own terms'), findsOneWidget);
    expect(await tester.runAsync(repos.userGlossary.listAll), hasLength(1));
  });

  testWidgets('a name a built-in figure has is refused', (tester) async {
    final repos = await pump(tester, initial: twoPullBys());
    await tester.enterText(
      find.byKey(const ValueKey('compound-name')),
      'Pull By',
    );
    await save(tester);
    expect(
      find.text(
        '"Pull By" is already the name of a figure or shorthand. Choose '
        'another name.',
      ),
      findsOneWidget,
    );
    expect(await tester.runAsync(repos.userGlossary.listAll), isEmpty);
  });

  testWidgets('a full Glossary says so, not that a field is too long', (
    tester,
  ) async {
    final repos = await pump(tester, initial: twoPullBys());
    // Rows written before there was a budget: past it by a few KB, in one
    // row, put there directly because the repository would now refuse it.
    await tester.runAsync(
      () => repos.db.customStatement(
        'INSERT INTO user_glossary_entries '
        '(id, kind, name, definition, description, created_at) '
        "VALUES ('old', 'compound', 'old', 'd', "
        "replace(hex(zeroblob(${maxUserGlossaryBytes + 1024})), '00', 'x'), 0)",
      ),
    );
    await save(tester);
    expect(find.textContaining('has reached its size limit'), findsOneWidget);
    expect(find.text('One of the fields is too long.'), findsNothing);
    expect(
      (await tester.runAsync(repos.userGlossary.listAll))!.map((e) => e.id),
      ['old'],
    );
  });

  testWidgets('a name is compared as it is stored, so two spellings of one '
      'role cannot both be saved', (tester) async {
    final existing = UserGlossaryEntry(
      id: 'other',
      kindName: UserGlossaryEntryKind.compound.name,
      name: 'role1s swing twice',
      definition: 'd',
      description: 'd',
      payload: twoPullBys().payload,
      createdAt: created,
    );
    final repos = await pump(tester, initial: twoPullBys(), stored: [existing]);
    await tester.enterText(
      find.byKey(const ValueKey('compound-name')),
      'Gents swing twice',
    );
    await save(tester);
    expect(find.textContaining('is already the name'), findsOneWidget);
    expect(
      [
        for (final e in (await tester.runAsync(repos.userGlossary.listAll))!)
          e.id,
      ],
      ['other'],
    );
  });

  testWidgets('editing a stored figure keeps its own name', (tester) async {
    final repos = await pump(
      tester,
      initial: twoPullBys(),
      stored: [twoPullBys()],
    );
    await tester.enterText(
      find.byKey(const ValueKey('compound-definition')),
      'Pull by twice.',
    );
    await save(tester);
    expect(find.byType(CompoundEditorScreen), findsNothing, reason: 'saved');
    final saved = (await tester.runAsync(
      () => repos.userGlossary.getById('pb2'),
    ))!;
    expect(saved.name, 'two pull bys');
    expect(saved.definition, 'Pull by twice.');
  });

  // The entry keeps its id, so two saves would still leave one row; what a
  // second save would also do is pop a second route, which is the check here.
  testWidgets('saving twice in quick succession saves and closes once', (
    tester,
  ) async {
    final repos = await pump(tester, initial: twoPullBys());
    await tester.enterText(
      find.byKey(const ValueKey('compound-name')),
      'my thing',
    );
    final button = find.byKey(const ValueKey('compound-editor-save'));
    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(await tester.runAsync(repos.userGlossary.listAll), hasLength(1));
    // A second save would also pop a second route: the page that opened the
    // editor.
    expect(find.byKey(const ValueKey('open')), findsOneWidget);
  });

  testWidgets('a figure\'s note is stored canonical and shown in the dialect', (
    tester,
  ) async {
    final initial = twoPullBys();
    final payload = Map<String, Object?>.of(
      initial.payload! as Map<String, Object?>,
    );
    final figures = [
      for (final f in payload['figures']! as List)
        Map<String, Object?>.of(f as Map<String, Object?>),
    ];
    figures[0]['note'] = 'role1s step in';
    payload['figures'] = figures;
    final repos = await pump(
      tester,
      initial: UserGlossaryEntry(
        id: initial.id,
        kindName: initial.kindName,
        name: initial.name,
        definition: initial.definition,
        description: initial.description,
        payload: payload,
        createdAt: initial.createdAt,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const ValueKey('figure-0-note')),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      'larks step in',
      reason: 'rendered into the dialect for editing',
    );
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-note')),
      'Larks step out',
    );
    await save(tester);
    final saved = (await tester.runAsync(
      () => repos.userGlossary.getById('pb2'),
    ))!;
    final definition = decodeCompoundDefinition(saved.payload, contraTaxonomy)!;
    expect(definition.figures.first.note, 'role1s step out');
  });

  testWidgets('a custom forward and back formation\'s words are shown in the '
      'dialect and stored canonical (#2808)', (tester) async {
    final initial = twoPullBys();
    final payload = Map<String, Object?>.of(
      initial.payload! as Map<String, Object?>,
    );
    payload['figures'] = [
      ...payload['figures']! as List,
      figureToJson(
        Figure(
          move: 'forward_and_back',
          params: const {'formation': 'custom', 'formationText': 'role2s'},
        ),
      ),
    ];
    final repos = await pump(
      tester,
      initial: UserGlossaryEntry(
        id: initial.id,
        kindName: initial.kindName,
        name: initial.name,
        definition: initial.definition,
        description: initial.description,
        payload: payload,
        createdAt: initial.createdAt,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('figure-2-summary')));
    await tester.pumpAndSettle();
    String shown() => tester
        .widget<EditableText>(
          find.descendant(
            of: find.byKey(const ValueKey('figure-2-formationText')),
            matching: find.byType(EditableText),
          ),
        )
        .controller
        .text;
    expect(shown(), 'robins', reason: 'rendered into the dialect for editing');
    await save(tester);
    final saved = (await tester.runAsync(
      () => repos.userGlossary.getById('pb2'),
    ))!;
    final definition = decodeCompoundDefinition(saved.payload, contraTaxonomy)!;
    expect(definition.figures.last.params['formationText'], 'role2s');
  });

  testWidgets('Save applies a move named exactly in a Move box still being '
      'typed in (AUTH-1)', (tester) async {
    final repos = await pump(
      tester,
      initial: twoPullBys(params: const [], bindings: const []),
    );
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-move-input')));
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'star',
    );
    await tester.pumpAndSettle();

    await save(tester);

    final saved = (await tester.runAsync(
      () => repos.userGlossary.getById('pb2'),
    ))!;
    final definition = decodeCompoundDefinition(saved.payload, contraTaxonomy)!;
    expect([for (final f in definition.figures) f.move], ['star', 'pull_by']);
  });

  testWidgets('custom figures are not offered as parts', (tester) async {
    await pump(tester, initial: twoPullBys());
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'custom',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('figure-0-move-option-custom')),
      findsNothing,
    );
    expect(
      tester
          .widget<FigureListEditor>(find.byType(FigureListEditor))
          .allowCustom,
      isFalse,
    );
  });

  testWidgets('a hey\'s ricochet slots name the dancers its line names '
      '(#3199)', (tester) async {
    await pump(
      tester,
      initial: UserGlossaryEntry(
        id: 'h2',
        kindName: UserGlossaryEntryKind.compound.name,
        name: 'half hey',
        definition: 'A half hey.',
        description: 'A half hey.',
        payload: CompoundDefinition(
          params: const [CompoundParam(key: 'ends', kind: ParamKind.dancerSet)],
          // States no first pass: its line reads the taxonomy's.
          figures: [
            testFigure(move: 'hey', params: const {'length': 'half'}),
          ],
          bindings: const [
            CompoundSlotBinding(
              figureIndex: 0,
              slotKey: 'pass2',
              paramKey: 'ends',
            ),
          ],
        ).toJson(),
        createdAt: created,
      ),
    );
    for (final (slot, label) in [
      ('rico1', 'robins ricochet, 1st time'),
      ('rico4', 'larks ricochet, 2nd time'),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('compound-binding-0-$slot')),
          matching: find.text(label),
        ),
        findsWidgets,
        reason: slot,
      );
    }
  });

  UserGlossaryEntry heyWithBoundFirstPass() => UserGlossaryEntry(
    id: 'h3',
    kindName: UserGlossaryEntryKind.compound.name,
    name: 'any hey',
    definition: 'A hey.',
    description: 'A hey.',
    payload: CompoundDefinition(
      params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
      figures: [
        testFigure(
          move: 'hey',
          params: const {'pass1': 'role2s', 'length': 'half'},
        ),
      ],
      bindings: const [
        CompoundSlotBinding(figureIndex: 0, slotKey: 'pass1', paramKey: 'who'),
      ],
    ).toJson(),
    createdAt: created,
  );

  testWidgets('a hey whose first pass is the figure\'s own parameter names no '
      'dancers for its ricochets (#3199)', (tester) async {
    await pump(tester, initial: heyWithBoundFirstPass());
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('compound-binding-0-rico1')),
        matching: find.text('first pair ricochets, 1st time'),
      ),
      findsWidgets,
    );
  });

  testWidgets('a mirror center is a slot only on a mirrored part (#2829)', (
    tester,
  ) async {
    await pump(tester, initial: twoPullBys());
    expect(
      find.byKey(const ValueKey('compound-binding-0-hand')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('compound-binding-0-center')),
      findsNothing,
    );
  });

  testWidgets('a mirrored part offers its center as a slot (#2829)', (
    tester,
  ) async {
    await pump(
      tester,
      initial: UserGlossaryEntry(
        id: 'mpb',
        kindName: UserGlossaryEntryKind.compound.name,
        name: 'mirror pull by',
        definition: 'A mirror pull by.',
        description: 'A mirror pull by.',
        payload: CompoundDefinition(
          params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
          figures: [
            Figure(
              move: 'pull_by',
              params: const {'who': 'neighbors', 'hand': 'mirror', 'beats': 2},
            ),
          ],
          bindings: const [
            CompoundSlotBinding(
              figureIndex: 0,
              slotKey: 'who',
              paramKey: 'who',
            ),
          ],
        ).toJson(),
        createdAt: created,
      ),
    );
    expect(
      find.byKey(const ValueKey('compound-binding-0-center')),
      findsOneWidget,
    );
  });

  for (final (ender, shown) in const [('face', true), ('circle', false)]) {
    testWidgets('a hall walk ending $ender offers whom it faces: $shown '
        '(#2911)', (tester) async {
      await pump(
        tester,
        initial: UserGlossaryEntry(
          id: 'hall-$ender',
          kindName: UserGlossaryEntryKind.compound.name,
          name: 'up and $ender',
          definition: 'A walk up the hall.',
          description: 'A walk up the hall.',
          payload: CompoundDefinition(
            params: const [
              CompoundParam(key: 'who', kind: ParamKind.dancerSet),
            ],
            figures: [
              testFigure(
                move: 'up_the_hall',
                params: {'who': 'everyone', 'ender': ender, 'beats': 8},
              ),
            ],
            bindings: const [
              CompoundSlotBinding(
                figureIndex: 0,
                slotKey: 'who',
                paramKey: 'who',
              ),
            ],
          ).toJson(),
          createdAt: created,
        ),
      );
      expect(
        find.byKey(const ValueKey('compound-binding-0-ender')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('compound-binding-0-faceWhom')),
        shown ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('a parameter of another kind is shown, disabled, with the '
      'reason', (tester) async {
    await pump(tester, initial: twoPullBys());
    await tester.tap(find.byKey(const ValueKey('compound-binding-0-who')));
    await tester.pumpAndSettle();
    final item = find.text(
      'hand (unavailable: its kind is hand; this setting\'s is dancers)',
    );
    expect(item, findsWidgets);
    final menuItem = tester.widget<MenuItemButton>(
      find.ancestor(of: item.last, matching: find.byType(MenuItemButton)).first,
    );
    expect(menuItem.onPressed, isNull, reason: 'the entry cannot be picked');
  });

  testWidgets('an English figure\'s Who names its own kind when a dancers '
      'parameter cannot fill it', (tester) async {
    // The maintainer, decision sheet question 20: the reason must not read
    // "its kind is dancers; this setting's is dancers", and a dancers
    // parameter still cannot fill the list.
    await pump(
      tester,
      initial: UserGlossaryEntry(
        id: 'st2',
        kindName: UserGlossaryEntryKind.compound.name,
        name: 'set and turn single',
        definition: 'Set, then turn single.',
        description: '',
        payload: CompoundDefinition(
          params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
          figures: [
            Figure(move: 'ecd_set', params: const {'beats': 4}),
            Figure(move: 'ecd_turn_single', params: const {'beats': 4}),
          ],
          bindings: const [],
          form: DanceForm.ecd.name,
        ).toJson(),
        createdAt: created,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('compound-binding-0-who')));
    await tester.pumpAndSettle();
    final item = find.text(
      'who (unavailable: its kind is dancers; this setting\'s is list of '
      'dancers)',
    );
    expect(item, findsWidgets);
    final menuItem = tester.widget<MenuItemButton>(
      find.ancestor(of: item.last, matching: find.byType(MenuItemButton)).first,
    );
    expect(menuItem.onPressed, isNull, reason: 'the entry cannot be picked');
  });

  testWidgets('an existing figure saves back unchanged in meaning, with its '
      'text stored canonically', (tester) async {
    final repos = await pump(tester, initial: twoPullBys());
    await tester.enterText(
      find.byKey(const ValueKey('compound-description')),
      'Two pull-bys; Larks start.',
    );
    await save(tester);

    final saved = (await tester.runAsync(
      () => repos.userGlossary.getById('pb2'),
    ))!;
    expect(saved.description, 'Two pull-bys; role1s start.');
    expect(saved.createdAt, created);
    final definition = decodeCompoundDefinition(saved.payload, contraTaxonomy)!;
    expect(definition.bindings, twoPullBysBindings);
    final expanded = expandCompound(definition, {
      'hand': 'left',
    }, contraTaxonomy)!;
    expect(expanded.map((f) => f.params['hand']), ['left', 'right']);
    expect(find.byType(CompoundEditorScreen), findsNothing, reason: 'closed');
  });

  testWidgets('an edit keeps the compound\'s form and the payload keys this '
      'build does not know (#1023)', (tester) async {
    final stored = twoPullBys();
    final initial = UserGlossaryEntry(
      id: stored.id,
      kindName: stored.kindName,
      name: stored.name,
      definition: stored.definition,
      description: stored.description,
      payload: {
        ...stored.payload! as Map<String, Object?>,
        'form': 'ecd',
        'later': {'kept': true},
      },
      createdAt: stored.createdAt,
    );
    final repos = await pump(tester, initial: initial);
    await tester.enterText(
      find.byKey(const ValueKey('compound-description')),
      'Edited.',
    );
    await save(tester);

    final saved = (await tester.runAsync(
      () => repos.userGlossary.getById('pb2'),
    ))!;
    final payload = saved.payload! as Map<String, Object?>;
    expect(payload['form'], 'ecd');
    expect(payload['later'], {'kept': true});
  });

  testWidgets('an unused parameter warns, and the user can go back or save '
      'anyway', (tester) async {
    final repos = await pump(
      tester,
      initial: twoPullBys(
        params: const [
          CompoundParam(key: 'hand', kind: ParamKind.handedness),
          CompoundParam(key: 'who', kind: ParamKind.dancerSet),
        ],
      ),
    );
    await save(tester);
    expect(find.text('Some parameters aren\'t used'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('compound-unused-back')));
    await tester.pumpAndSettle();
    expect(find.byType(CompoundEditorScreen), findsOneWidget);
    expect(await tester.runAsync(repos.userGlossary.listAll), isEmpty);

    await save(tester);
    await tester.tap(find.byKey(const ValueKey('compound-unused-save')));
    await tester.pumpAndSettle();
    expect(find.byType(CompoundEditorScreen), findsNothing);
    expect(await tester.runAsync(repos.userGlossary.listAll), hasLength(1));
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    await pump(tester, initial: twoPullBys());
    await tester.enterText(
      find.byKey(const ValueKey('compound-notes')),
      'something',
    );
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.text('You have unsaved changes to this figure.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('compound-discard')));
    await tester.pumpAndSettle();
    expect(find.byType(CompoundEditorScreen), findsNothing);
  });

  group('the toolbar at a phone\'s width and a large text size', () {
    final term = UserGlossaryEntry(
      id: 'term-id',
      kindName: UserGlossaryEntryKind.term.name,
      name: 'gypsy',
      definition: 'Walk around.',
      description: 'Eyes on your partner.',
      payload: glossaryTermPayload('contra'),
      createdAt: created,
    );

    Future<void> open(
      WidgetTester tester,
      CompoundEditorScreen screen, {
      required Locale locale,
      required double scale,
    }) async {
      await tester.binding.setSurfaceSize(const Size(320, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(dialect.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: RepositoriesScope(
              repositories: repos,
              child: ActiveDialectScope(notifier: dialect, child: child!),
            ),
          ),
          home: screen,
        ),
      );
      await tester.pumpAndSettle();
    }

    // Every title the editor has: a new entry, a new term, an edit, and a
    // term being made a figure.
    final screens = {
      'new': () => const CompoundEditorScreen(),
      'new term': () => const CompoundEditorScreen(termsOnly: true),
      'edit': () => CompoundEditorScreen(initial: twoPullBys()),
      'make a figure': () =>
          CompoundEditorScreen(initial: term, convertToFigure: true),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets('$name: in French at 2x, Save is an icon and nothing '
          'overflows', (tester) async {
        await open(tester, screen(), locale: const Locale('fr'), scale: 2);
        expect(tester.takeException(), isNull);
        final save = find.byKey(const ValueKey('compound-editor-save'));
        expect(
          find.descendant(of: save, matching: find.byIcon(Icons.check)),
          findsOneWidget,
        );
        expect(find.byTooltip('Enregistrer'), findsOneWidget);
      });
    }

    testWidgets('where it fits, Save is still a word', (tester) async {
      await open(
        tester,
        const CompoundEditorScreen(),
        locale: const Locale('en'),
        scale: 1,
      );
      final save = find.byKey(const ValueKey('compound-editor-save'));
      expect(
        find.descendant(of: save, matching: find.text('Save')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: save, matching: find.byIcon(Icons.check)),
        findsNothing,
      );
    });
  });
}

const twoPullBysBindings = [
  CompoundSlotBinding(figureIndex: 0, slotKey: 'hand', paramKey: 'hand'),
  CompoundSlotBinding(
    figureIndex: 1,
    slotKey: 'hand',
    paramKey: 'hand',
    source: CompoundBindingSource.opposite,
  ),
];
