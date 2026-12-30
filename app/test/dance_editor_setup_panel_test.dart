import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/dance_editor_setup.dart';
import 'support/l10n_harness.dart';
import 'support/starting_figures.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);

/// The setup panel (Credits, formation and music): when it starts folded,
/// what its summary says, that Save opens it to show an error inside, and
/// that its fields share rows only where they fit.
Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  String? danceId,
  Size size = const Size(1200, 2400),
}) async {
  await tester.binding.setSurfaceSize(size);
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
      // A fresh screen on each pump, so a second pump in a test starts over.
      home: DanceEditorScreen(key: UniqueKey(), danceId: danceId),
    ),
  );
  await tester.pumpAndSettle();
}

Future<CompendiumRepositories> _ecdDance() async {
  final repos = openTestRepositories();
  // ignore: unused_result
  await repos.choreographers.upsert(Choreographer(id: 'c1', name: 'Pat Shaw'));
  await repos.dances.create(
    Dance(
      id: 'd1',
      title: 'Hole in the Wall',
      form: DanceForm.ecd,
      authorIds: const ['c1'],
      formation: const Formation(FormationShape.dupleMinor, improper: true),
      meter: '3/2',
      musicalKey: 'D minor',
      createdAt: _now,
      updatedAt: _now,
    ),
  );
  return repos;
}

final _summary = find.byKey(const ValueKey('setup-summary'));
final _formation = find.byKey(const ValueKey('formation-field'));

void main() {
  testWidgets('an existing dance opens with the panel folded to a summary', (
    tester,
  ) async {
    await _pump(tester, await _ecdDance(), danceId: 'd1');
    expect(_formation, findsNothing);
    expect(
      tester.widget<Text>(_summary).data,
      'Pat Shaw · English (ECD) · Duple minor · Starts improper · 3/2 · D minor',
    );
    await openDanceEditorSetup(tester);
    expect(_formation, findsOneWidget);
    // Open, the summary gives way to the fields.
    expect(_summary, findsNothing);
  });

  testWidgets('a new dance opens the panel on a wide form, not on a phone', (
    tester,
  ) async {
    await _pump(tester, openTestRepositories());
    expect(_formation, findsOneWidget);
    expect(_summary, findsNothing);

    await _pump(tester, openTestRepositories(), size: const Size(390, 2400));
    expect(_formation, findsNothing);
    expect(_summary, findsOneWidget);
  });

  testWidgets('a folded panel leaves the focus order, and an open one '
      'rejoins it', (tester) async {
    await _pump(tester, await _ecdDance(), danceId: 'd1');
    // Each field's own node, which the field creates below its EditableText;
    // `Focus.of` would find the wrapper above it instead.
    List<FocusNode> nodes() => tester
        .widgetList<EditableText>(
          find.descendant(
            of: find.byKey(const ValueKey('setup-tile'), skipOffstage: false),
            matching: find.byType(EditableText, skipOffstage: false),
            skipOffstage: false,
          ),
        )
        // A dropdown's closed value is read-only text that never takes focus
        // itself (the dropdown does), so only the fields typed into count.
        .where((field) => !field.readOnly)
        .map((field) => field.focusNode)
        .toList();
    expect(nodes(), isNotEmpty);
    for (final node in nodes()) {
      expect(node.canRequestFocus, isFalse);
    }
    await openDanceEditorSetup(tester);
    // The More about the set panel folds inside it, as Phrase structure does.
    await tester.tap(find.byKey(const ValueKey('set-fields-summary')));
    await tester.pumpAndSettle();
    for (final node in nodes()) {
      expect(node.canRequestFocus, isTrue);
    }
  });

  testWidgets('Save opens a folded panel to show the error inside it', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      Dance(id: 'd1', title: 'Contra', createdAt: _now, updatedAt: _now),
    );
    await _pump(tester, repos, danceId: 'd1');
    await openDanceEditorSetup(tester);
    await tester.enterText(find.byKey(const ValueKey('phrase-field')), 'x*y');
    await tester.pumpAndSettle();
    // Fold it again, error unseen.
    await tester.tap(find.text('Credits, formation and music'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('phrase-field')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('phrase-field')), findsOneWidget);
    final field = tester.state<FormFieldState<String>>(
      find.byKey(const ValueKey('phrase-field')),
    );
    expect(field.hasError, isTrue);
    expect((await repos.dances.getById('d1'))!.title, 'Contra');
  });

  testWidgets('type and formation share a row on a wide form, and stack on '
      'a phone', (tester) async {
    final repos = openTestRepositories();
    await repos.settings.set(kDefaultDanceFormKey, 'ecd');
    final type = find.byKey(const ValueKey('form-field'));
    await _pump(tester, repos);
    expect(tester.getTopLeft(type).dy, tester.getTopLeft(_formation).dy);
    // An English dance's two credit lines share a row too.
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('authors-credit-line'))).dy,
      tester
          .getTopLeft(find.byKey(const ValueKey('interpreters-credit-line')))
          .dy,
    );

    await _pump(tester, repos, size: const Size(390, 2400));
    await openDanceEditorSetup(tester);
    expect(
      tester.getTopLeft(_formation).dy,
      greaterThan(tester.getBottomLeft(type).dy),
    );
  });

  testWidgets('on a phone, Save scrolls the error in a folded panel onto the '
      'screen', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      Dance(id: 'd1', title: 'Contra', createdAt: _now, updatedAt: _now),
    );
    const size = Size(390, 844);
    await _pump(tester, repos, danceId: 'd1', size: size);
    await openDanceEditorSetup(tester);
    final phrase = find.byKey(const ValueKey('phrase-field'));
    await tester.ensureVisible(phrase);
    await tester.enterText(phrase, 'x*y');
    await tester.pumpAndSettle();
    final header = find.text('Credits, formation and music');
    await tester.ensureVisible(header);
    await tester.pumpAndSettle();
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(phrase, findsNothing);

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    final rect = tester.getRect(phrase);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(size.height));
  });

  group('Save after the list has let go of Title and the panel '
      '(pre-release audit finding GAPF-01)', () {
    final titleField = find.byKey(
      const ValueKey('title-field'),
      skipOffstage: false,
    );

    Future<void> scrollToEnd(WidgetTester tester) async {
      // A focused field would keep its list item alive.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final list = tester.state<ScrollableState>(find.byType(Scrollable).first);
      list.position.jumpTo(list.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(titleField, findsNothing, reason: 'the list let go of Title');
    }

    testWidgets('an empty Title shows its own message, not a failed save', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // Enough rows for the form to scroll Title out of the list.
      await saveStandStillStartingFigures(repos);
      await _pump(tester, repos, size: const Size(390, 844));
      await scrollToEnd(tester);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.text('Title is required'), findsOneWidget);
      expect(find.textContaining("Couldn't save the dance"), findsNothing);
      expect(find.byType(DanceEditorScreen), findsOneWidget);
      expect((await tester.runAsync(repos.dances.listAll))!, isEmpty);
    });

    testWidgets('a phrase structure that does not read opens the panel at '
        'its message', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(id: 'd1', title: 'Contra', createdAt: _now, updatedAt: _now),
      );
      const size = Size(1200, 400);
      await _pump(tester, repos, danceId: 'd1', size: size);
      await openDanceEditorSetup(tester);
      final phrase = find.byKey(const ValueKey('phrase-field'));
      await tester.ensureVisible(phrase);
      await tester.enterText(phrase, 'not a phrase structure !!');
      await tester.pumpAndSettle();
      await scrollToEnd(tester);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.textContaining("Couldn't save the dance"), findsNothing);
      final field = tester.widget<TextField>(
        find.descendant(of: phrase, matching: find.byType(TextField)),
      );
      expect(field.decoration?.errorText, isNotNull);
      final rect = tester.getRect(phrase);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(size.height));
    });
    testWidgets('an English dance\'s tempo out of range shows its own '
        'message, not a failed save (#2969)', (tester) async {
      final repos = await _ecdDance();
      const size = Size(1200, 400);
      await _pump(tester, repos, danceId: 'd1', size: size);
      await openDanceEditorSetup(tester);
      final tempo = find.byKey(const ValueKey('tempo-field'));
      await tester.ensureVisible(tempo);
      await tester.enterText(tempo, '20');
      await tester.pumpAndSettle();
      await scrollToEnd(tester);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.textContaining("Couldn't save the dance"), findsNothing);
      expect(find.byType(DanceEditorScreen), findsOneWidget);
      expect(
        tester.state<FormFieldState<String>>(tempo).hasError,
        isTrue,
        reason: 'the form went back to the top and validated there',
      );
      expect(
        (await tester.runAsync(() => repos.dances.getById('d1')))!.tempo,
        isNull,
      );
    });
  });

  testWidgets('a panel folded on a new dance stays folded after the list lets '
      'it go and builds it again', (tester) async {
    await _pump(tester, openTestRepositories(), size: const Size(1200, 400));
    await tester.tap(find.text('Credits, formation and music'));
    await tester.pumpAndSettle();
    expect(_summary, findsOneWidget);
    // A focused Title would keep its list item, the panel's, alive.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final list = tester.state<ScrollableState>(find.byType(Scrollable).first);
    list.position.jumpTo(list.position.maxScrollExtent);
    await tester.pumpAndSettle();
    // Gone from the lazy list, so it is built afresh on the way back.
    expect(
      find.byKey(const ValueKey('setup-tile'), skipOffstage: false),
      findsNothing,
    );
    list.position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(_summary, findsOneWidget);
    expect(_formation, findsNothing);
  });

  testWidgets('a field keeps its focus when a resize moves it between rows', (
    tester,
  ) async {
    await _pump(tester, openTestRepositories());
    final detail = find.byKey(const ValueKey('formation-detail-field'));
    await tester.tap(detail);
    await tester.pumpAndSettle();
    bool focused() => tester
        .widget<EditableText>(
          find.descendant(of: detail, matching: find.byType(EditableText)),
        )
        .focusNode
        .hasFocus;
    expect(focused(), isTrue);
    final wideTop = tester.getTopLeft(detail).dy;

    await tester.binding.setSurfaceSize(const Size(420, 2400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(detail).dy, isNot(wideTop));
    expect(focused(), isTrue);
  });

  group('Tempo (#2969)', () {
    final tempo = find.byKey(const ValueKey('tempo-field'));

    Future<CompendiumRepositories> withTempo(int? bpm) async {
      final repos = await _ecdDance();
      final dance = (await repos.dances.getById('d1'))!;
      await repos.dances.update(
        dance.copyWith(tempo: bpm, clearTempo: bpm == null),
      );
      return repos;
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
    }

    testWidgets('loads, takes digits only, and saves a whole number', (
      tester,
    ) async {
      final repos = await withTempo(112);
      await _pump(tester, repos, danceId: 'd1');
      await openDanceEditorSetup(tester);
      expect(tester.widget<TextFormField>(tempo).controller?.text, '112');

      await tester.enterText(tempo, '1a2.0x');
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(tempo).controller?.text, '120');
      await save(tester);
      expect((await repos.dances.getById('d1'))!.tempo, 120);
    });

    testWidgets('an empty field clears the stored tempo', (tester) async {
      final repos = await withTempo(112);
      await _pump(tester, repos, danceId: 'd1');
      await openDanceEditorSetup(tester);
      await tester.enterText(tempo, '');
      await tester.pumpAndSettle();
      await save(tester);
      expect((await repos.dances.getById('d1'))!.tempo, isNull);
    });

    for (final (typed, accepted) in [
      ('29', false),
      ('30', true),
      ('300', true),
      ('301', false),
      ('0', false),
    ]) {
      testWidgets('$typed is ${accepted ? 'saved' : 'refused'}', (
        tester,
      ) async {
        final repos = await withTempo(null);
        await _pump(tester, repos, danceId: 'd1');
        await openDanceEditorSetup(tester);
        await tester.enterText(tempo, typed);
        await tester.pumpAndSettle();
        await save(tester);
        // A saved dance closes the editor; a refused one keeps it, with the
        // message on the field.
        if (!accepted) {
          expect(tester.state<FormFieldState<String>>(tempo).hasError, isTrue);
        }
        expect(
          (await repos.dances.getById('d1'))!.tempo,
          accepted ? int.parse(typed) : isNull,
        );
      });
    }

    testWidgets('only an English dance has the field', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(id: 'd1', title: 'Contra', createdAt: _now, updatedAt: _now),
      );
      await _pump(tester, repos, danceId: 'd1');
      // Not in More details either, where another form once kept its music.
      final more = find.byKey(const ValueKey('more-details-tile'));
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('meter-field'), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('tempo-field'), skipOffstage: false),
        findsNothing,
      );
    });
  });

  group('Counted in, a stated beats per bar (#2970)', () {
    final count = find.byKey(const ValueKey('beats-per-bar-field'));

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
    }

    testWidgets('takes digits only, re-counts the bars and saves', (
      tester,
    ) async {
      final repos = await _ecdDance();
      await _pump(tester, repos, danceId: 'd1');
      await openDanceEditorSetup(tester);
      expect(tester.widget<TextFormField>(count).controller?.text, '');
      await tester.enterText(count, 'x2');
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(count).controller?.text, '2');
      await save(tester);
      expect((await repos.dances.getById('d1'))!.beatsPerBar, 2);
    });

    for (final (typed, accepted) in [
      ('0', false),
      ('1', true),
      ('12', true),
      ('13', false),
    ]) {
      testWidgets('$typed is ${accepted ? 'saved' : 'refused'}', (
        tester,
      ) async {
        final repos = await _ecdDance();
        await _pump(tester, repos, danceId: 'd1');
        await openDanceEditorSetup(tester);
        await tester.enterText(count, typed);
        await tester.pumpAndSettle();
        await save(tester);
        if (!accepted) {
          expect(tester.state<FormFieldState<String>>(count).hasError, isTrue);
        }
        expect(
          (await repos.dances.getById('d1'))!.beatsPerBar,
          accepted ? int.parse(typed) : isNull,
        );
      });
    }

    testWidgets('only an English dance has the field', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(id: 'd1', title: 'Contra', createdAt: _now, updatedAt: _now),
      );
      await _pump(tester, repos, danceId: 'd1');
      final more = find.byKey(const ValueKey('more-details-tile'));
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      // The Meter field is there, in the Phrase structure panel, so the
      // fields were built and searched.
      expect(
        find.byKey(const ValueKey('meter-field'), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('beats-per-bar-field'), skipOffstage: false),
        findsNothing,
      );
    });
  });

  group('the Phrase structure panel', () {
    final phraseSummary = find.byKey(
      const ValueKey('phrase-structure-summary'),
    );
    final phraseTile = find.byKey(const ValueKey('phrase-structure-tile'));

    testWidgets('folds to the labels and beats of the structure, and opens '
        'to its fields', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(id: 'd1', title: 'Contra', createdAt: _now, updatedAt: _now),
      );
      await _pump(tester, repos, danceId: 'd1');
      await openDanceEditorSetup(tester, phraseStructure: false);
      expect(tester.widget<Text>(phraseSummary).data, 'A1 A2 B1 B2 · 64 beats');
      expect(find.byKey(const ValueKey('meter-field')), findsNothing);
      expect(find.byKey(const ValueKey('phrase-rows')), findsNothing);

      await openDanceEditorPhraseStructure(tester);
      for (final key in ['phrase-rows', 'meter-field', 'phrase-field']) {
        expect(
          find.descendant(of: phraseTile, matching: find.byKey(ValueKey(key))),
          findsOneWidget,
          reason: key,
        );
      }
      // Open, the summary gives way to the rows' own line.
      expect(phraseSummary, findsNothing);
      expect(find.byKey(const ValueKey('phrase-rows-summary')), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('phrase-row-0-phrases')),
        '6',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Phrase structure').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(phraseSummary).data,
        'A1 A2 B1 B2 C1 C2 · 96 beats',
      );
    });

    testWidgets("folds an English dance's named phrases to their labels, "
        'and text that does not read to the text', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Named',
          form: DanceForm.ecd,
          phraseStructure: 'A:2*4*2 + B:1*8*2',
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pump(tester, repos, danceId: 'd1');
      await openDanceEditorSetup(tester, phraseStructure: false);
      expect(tester.widget<Text>(phraseSummary).data, 'A1 A2 B · 32 beats');

      await openDanceEditorPhraseStructure(tester);
      // Named, the rows give way to the named phrases.
      expect(find.byKey(const ValueKey('named-phrases')), findsOneWidget);
      expect(find.byKey(const ValueKey('phrase-rows')), findsNothing);
      expect(find.byKey(const ValueKey('phrase-field')), findsNothing);
      await tester.tap(find.text('Phrase structure').first);
      await tester.pumpAndSettle();

      // A contra dance's text that does not read shows as typed.
      await repos.dances.create(
        Dance(id: 'd2', title: 'Contra', createdAt: _now, updatedAt: _now),
      );
      await _pump(tester, repos, danceId: 'd2');
      await openDanceEditorSetup(tester);
      await tester.enterText(
        find.byKey(const ValueKey('phrase-field')),
        '2*8*2 +',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Phrase structure').first);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(phraseSummary).data, '2*8*2 +');
    });

    testWidgets('folded inside an open setup panel, its fields leave the '
        'focus order, and open, they rejoin it', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(id: 'd1', title: 'Contra', createdAt: _now, updatedAt: _now),
      );
      await _pump(tester, repos, danceId: 'd1');
      await openDanceEditorSetup(tester, phraseStructure: false);
      List<FocusNode> nodes() => tester
          .widgetList<EditableText>(
            find.descendant(
              of: find.byKey(
                const ValueKey('phrase-structure-tile'),
                skipOffstage: false,
              ),
              matching: find.byType(EditableText, skipOffstage: false),
              skipOffstage: false,
            ),
          )
          .map((field) => field.focusNode)
          .toList();
      // The rows' three fields, the Meter and the phrase structure's text.
      expect(nodes(), hasLength(5));
      for (final node in nodes()) {
        expect(node.canRequestFocus, isFalse);
      }
      // The setup panel's own fields outside it still take focus.
      final formationDetail = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const ValueKey('formation-detail-field')),
          matching: find.byType(EditableText),
        ),
      );
      expect(formationDetail.focusNode.canRequestFocus, isTrue);

      await openDanceEditorPhraseStructure(tester);
      for (final node in nodes()) {
        expect(node.canRequestFocus, isTrue);
      }
    });

    testWidgets('says Free form for free-form patter, which has only its '
        'Meter', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Patter',
          form: DanceForm.square,
          squareKind: SquareKind.patter,
          freeForm: true,
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pump(tester, repos, danceId: 'd1');
      await openDanceEditorSetup(tester, phraseStructure: false);
      expect(tester.widget<Text>(phraseSummary).data, 'Free form');
      await openDanceEditorPhraseStructure(tester);
      expect(find.byKey(const ValueKey('meter-field')), findsOneWidget);
      expect(find.byKey(const ValueKey('phrase-rows')), findsNothing);
      expect(find.byKey(const ValueKey('phrase-field')), findsNothing);
    });

    testWidgets('a failed Save opens it, and the setup panel, at the '
        'message of a field folded inside it', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(id: 'd1', title: 'Contra', createdAt: _now, updatedAt: _now),
      );
      const size = Size(1200, 700);
      await _pump(tester, repos, danceId: 'd1', size: size);
      await openDanceEditorSetup(tester);
      final phrase = find.byKey(const ValueKey('phrase-field'));
      await tester.enterText(phrase, '2*8*2 +');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      // Both panels folded again, the inner one first.
      for (final title in [
        'Phrase structure',
        'Credits, formation and music',
      ]) {
        final header = find.text(title).first;
        await tester.ensureVisible(header);
        await tester.pumpAndSettle();
        await tester.tap(header);
        await tester.pumpAndSettle();
      }
      expect(_summary, findsOneWidget);
      expect(phrase, findsNothing);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.textContaining("Couldn't save the dance"), findsNothing);
      expect(phrase, findsOneWidget, reason: 'both panels opened');
      expect(tester.state<FormFieldState<String>>(phrase).hasError, isTrue);
      final rect = tester.getRect(phrase);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(size.height));
      expect(
        (await tester.runAsync(
          () => repos.dances.getById('d1'),
        ))!.phraseStructure.raw,
        '',
      );
    });
  });
}
