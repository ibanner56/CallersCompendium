// Suggested and the program's event rules (#2345): a dance that would break
// an applied rule where the dance will go is marked, names the rule, and is
// listed after every other dance; nothing is hidden, and with Event rules
// off, Suggestions off, no rules applied, or another sort, the list is the
// one the picker shows without rules.
import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/event_rules_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/suggestions_scope.dart';
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_app/src/search/event_rule_check.dart';
import 'package:compendium_app/src/widgets/active_criteria_row.dart';
import 'package:compendium_app/src/widgets/collection_picker.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';
import 'package:compendium_app/src/widgets/picker_suggestions.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

class _FixedClock extends SearchClock {
  const _FixedClock();

  @override
  DateTime today() => DateTime.utc(2026, 6, 15);
}

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  form: DanceForm.contra,
  formation: const Formation(FormationShape.dupleImproper),
  status: DanceStatus.active,
  figures: const [],
  customFields: const [],
  hook: '',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

/// The reverse of the plain order, with one reason each.
Future<SuggestionRanking> _reversed(SuggestionRequest request) => Future.value(
  SuggestionRanking([
    for (final (i, dance) in request.candidates.reversed.indexed)
      RankedSuggestion(
        danceId: dance.id,
        score: -i.toDouble(),
        ranked: true,
        reasons: const [
          SuggestionReason(
            SuggestionReasonKind.fitsCurve,
            factor: SuggestionFactor.difficultyCurve,
            effect: 0.5,
          ),
        ],
      ),
  ]),
);

final _atMostOne = EventRule.of(
  id: 'r1',
  savedSearchId: 'petronella',
  quantifier: EventRuleQuantifier.atMost,
  count: 1,
  scope: EventRuleScope.wholeProgram,
);

const _sentence = 'At most 1 dance matching "Petronella" in the whole program';

/// One petronella (p1) already in the program; the program adds at the end.
final _context = PickerProgramContext(
  programId: 'prog',
  position: SuggestionPosition.atEnd([
    ProgramSlot(id: 's0', position: 0, danceId: 'p1'),
  ]),
);

/// The rule check, as the app's [checkCandidateEventRules] answers it:
/// petronellas are p1 and p2. Records each call; [hold] makes the next call
/// wait for the test.
class _Rules {
  _Rules({this.nickname});

  /// The rule's nickname (#2341), or null for a rule known by its sentence.
  final String? nickname;
  final calls = <(SuggestionPosition, List<String>)>[];
  Completer<void>? hold;
  bool fail = false;

  Future<CandidateRuleMarks> check(
    SuggestionPosition position,
    List<String> ids,
  ) async {
    calls.add((position, ids));
    final rule = nickname == null
        ? _atMostOne
        : EventRule.of(
            id: _atMostOne.id,
            savedSearchId: _atMostOne.savedSearchId,
            quantifier: EventRuleQuantifier.atMost,
            count: 1,
            scope: EventRuleScope.wholeProgram,
            nickname: nickname,
          );
    final wait = hold;
    if (wait != null) await wait.future;
    if (fail) throw StateError('check failed');
    return CandidateRuleMarks(
      check: CandidateRuleCheck(
        position: position,
        rules: [rule],
        matchingDanceIds: {
          rule.id: {'p1', 'p2'},
        },
      ),
      searchNames: {rule.id: 'Petronella'},
    );
  }
}

class _Harness {
  _Harness(
    this.suggestions,
    this.rulesOn,
    this.withRules,
    this.revision,
    this.context,
  );
  final ValueNotifier<bool> suggestions;
  final ValueNotifier<bool> rulesOn;

  /// The host's [PickerEventRules.revision].
  final ValueNotifier<int> revision;

  /// The program context, as the builder sets it after an add.
  final ValueNotifier<PickerProgramContext> context;

  /// Whether the picker is given the program's rules (a program that
  /// applies none passes none).
  final ValueNotifier<bool> withRules;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  required _Rules? rules,
  bool suggestions = true,
  bool rulesOn = true,
  bool inEveryOrder = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(1200, 3000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repos = openTestRepositories();
  for (final (id, title) in [
    ('a', 'Alpha'),
    ('b', 'Bravo'),
    ('p1', 'Petronella One'),
    ('p2', 'Apple Petronella'),
  ]) {
    await repos.dances.create(_dance(id, title));
  }
  final suggestionsOn = ValueNotifier(suggestions);
  addTearDown(suggestionsOn.dispose);
  final rulesEnabled = ValueNotifier(rulesOn);
  addTearDown(rulesEnabled.dispose);
  final withRules = ValueNotifier(rules != null);
  addTearDown(withRules.dispose);
  final revision = ValueNotifier(0);
  addTearDown(revision.dispose);
  final programContext = ValueNotifier(_context);
  addTearDown(programContext.dispose);
  final settings = ValueNotifier<SuggestionSettingsRead>((
    settings: const SuggestionSettings(),
    isNewer: false,
  ));
  addTearDown(settings.dispose);
  final data = await CollectionData.load(repos);
  await tester.pumpWidget(
    MaterialApp(
      // A new picker each time, never the state of one pumped before.
      key: UniqueKey(),
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: RepositoriesScope(
          repositories: repos,
          child: SuggestionsEnabledScope(
            notifier: suggestionsOn,
            child: SuggestionSettingsScope(
              notifier: settings,
              child: EventRulesEnabledScope(
                notifier: rulesEnabled,
                child: ListenableBuilder(
                  listenable: Listenable.merge([
                    withRules,
                    revision,
                    programContext,
                  ]),
                  builder: (context, _) => CollectionPicker(
                    data: data,
                    dialect: Dialect.larksRobins,
                    enrichment: SearchEnrichment.empty,
                    onAddDance: (_) {},
                    programContext: programContext.value,
                    rankSuggestions: _reversed,
                    eventRules: withRules.value && rules != null
                        ? PickerEventRules(
                            check: rules.check,
                            revision: revision.value,
                            inEveryOrder: inEveryOrder,
                          )
                        : null,
                    clock: const _FixedClock(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(
    suggestionsOn,
    rulesEnabled,
    withRules,
    revision,
    programContext,
  );
}

List<String> _titles(WidgetTester tester) => tester
    .widgetList<DanceListTile>(find.byType(DanceListTile))
    .map((t) => t.entry.title)
    .toList();

Future<void> _chooseSuggested(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('picker-sort')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('sort-suggested')));
  await tester.pumpAndSettle();
}

Future<void> _chooseTitleSort(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('picker-sort')));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(PopupMenuItem<Object>, 'Title'));
  await tester.pumpAndSettle();
}

Finder _marker(String id) => find.byKey(ValueKey('suggestion-rule-marker-$id'));

final _anyMarker = find.byType(SuggestionRuleMarker);

/// The plain order, and the ranking without rules (the reverse of it).
const _plain = ['Alpha', 'Apple Petronella', 'Bravo', 'Petronella One'];
const _ranked = ['Petronella One', 'Bravo', 'Apple Petronella', 'Alpha'];

/// The ranking with the petronellas marked and listed last, in ranking
/// order: the one already in the program is marked too (a second one). A
/// petronella comes before an unmarked dance in every other order, so
/// marking moves it in each.
const _marked = ['Bravo', 'Alpha', 'Petronella One', 'Apple Petronella'];

void main() {
  testWidgets('a dance that would break a rule is marked with an icon and '
      'text naming the rule, and listed after every unmarked dance', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules = _Rules();
    await _pump(tester, rules: rules);
    await _chooseSuggested(tester);

    expect(_titles(tester), _marked);
    expect(rules.calls, hasLength(1));
    expect(rules.calls.single.$1, _context.position);
    expect(rules.calls.single.$2.toSet(), {'a', 'b', 'p1', 'p2'});

    for (final id in ['p1', 'p2']) {
      final marker = _marker(id);
      expect(marker, findsOneWidget, reason: id);
      expect(
        find.descendant(of: marker, matching: find.byIcon(Icons.rule)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: marker,
          matching: find.text('Would break: $_sentence'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(marker),
        matchesSemantics(label: 'Would break the event rule: $_sentence'),
      );
    }
    expect(_marker('a'), findsNothing);
    expect(_marker('b'), findsNothing);
    // The reason line is still there, under the marker.
    expect(find.byKey(const ValueKey('suggestion-reason-p2')), findsOneWidget);

    // Why? names the rule first.
    await tester.tap(find.byKey(const ValueKey('picker-why-p2')));
    await tester.pumpAndSettle();
    final dialog = find.byKey(const ValueKey('suggestion-why-dialog'));
    expect(
      find.descendant(
        of: dialog,
        matching: find.text('Would break: $_sentence'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the program\'s event rules mark dances but are not criteria: '
      'no chip names them, and none can remove them (#3087)', (tester) async {
    final rules = _Rules();
    await _pump(tester, rules: rules, inEveryOrder: true);
    await _chooseSuggested(tester);
    expect(_marker('p1'), findsOneWidget);

    expect(find.byType(ActiveCriteriaRow), findsOneWidget);
    expect(tester.getSize(find.byType(ActiveCriteriaRow)).height, 0);
    expect(find.byType(InputChip), findsNothing);
    expect(find.byKey(const ValueKey('criteria-advanced')), findsNothing);
  });

  testWidgets('a rule with a nickname is shown by it, as the rule picker and '
      'Manage rules title it, not by its sentence (#2530), and read with its '
      'sentence (#2535)', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, rules: _Rules(nickname: 'Family petronella'));
    await _chooseSuggested(tester);

    for (final id in ['p1', 'p2']) {
      final marker = _marker(id);
      expect(
        find.descendant(
          of: marker,
          matching: find.text('Would break: Family petronella'),
        ),
        findsOneWidget,
        reason: id,
      );
      expect(
        find.descendant(of: marker, matching: find.textContaining(_sentence)),
        findsNothing,
        reason: id,
      );
      expect(
        tester.getSemantics(marker),
        matchesSemantics(
          label: 'Would break the event rule: Family petronella ($_sentence)',
        ),
      );
    }

    // Why? names it the same way.
    await tester.tap(find.byKey(const ValueKey('picker-why-p2')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('suggestion-why-dialog')),
        matching: find.text('Would break: Family petronella'),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(
        find.descendant(
          of: find.byKey(const ValueKey('suggestion-why-rule-0')),
          matching: find.byType(SuggestionRuleMarker),
        ),
      ),
      matchesSemantics(
        label: 'Would break the event rule: Family petronella ($_sentence)',
      ),
    );
    semantics.dispose();
  });

  testWidgets('the ranking shows unmarked first; the marks and the new order '
      'follow when the check finishes', (tester) async {
    final rules = _Rules()..hold = Completer<void>();
    await _pump(tester, rules: rules);
    await tester.tap(find.byKey(const ValueKey('picker-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sort-suggested')));
    // Not pumpAndSettle: the spinner animates while the check runs.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(_titles(tester), _ranked);
    expect(_anyMarker, findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    rules.hold!.complete();
    await tester.pumpAndSettle();
    expect(_titles(tester), _marked);
    expect(_anyMarker, findsNWidgets(2));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('the same dances are listed with and without rules applied', (
    tester,
  ) async {
    final rules = _Rules();
    final harness = await _pump(tester, rules: rules);
    await _chooseSuggested(tester);
    final withRules = _titles(tester);
    expect(withRules, _marked);

    harness.withRules.value = false;
    await tester.pumpAndSettle();
    final without = _titles(tester);
    expect(without, _ranked);
    expect(_anyMarker, findsNothing);

    expect(withRules.toSet(), without.toSet());
    expect(withRules, hasLength(without.length));
  });

  group('the list for a fixed fixture equals the list without this change', () {
    /// The titles the picker shows without rules, Suggested chosen or not.
    Future<List<String>> baseline(
      WidgetTester tester, {
      required bool suggested,
      bool suggestions = true,
    }) async {
      await _pump(tester, rules: null, suggestions: suggestions);
      if (suggested) await _chooseSuggested(tester);
      return _titles(tester);
    }

    testWidgets('with Event rules off', (tester) async {
      final expected = await baseline(tester, suggested: true);
      expect(expected, _ranked);

      final rules = _Rules();
      final harness = await _pump(tester, rules: rules, rulesOn: false);
      await _chooseSuggested(tester);
      expect(_titles(tester), expected);
      expect(_anyMarker, findsNothing);
      expect(rules.calls, isEmpty);

      // Turned on, the same picker marks; turned off again, it goes back.
      harness.rulesOn.value = true;
      await tester.pumpAndSettle();
      expect(_titles(tester), _marked);
      harness.rulesOn.value = false;
      await tester.pumpAndSettle();
      expect(_titles(tester), expected);
      expect(_anyMarker, findsNothing);
    });

    testWidgets('with Suggestions off', (tester) async {
      final expected = await baseline(
        tester,
        suggested: false,
        suggestions: false,
      );
      expect(expected, _plain);

      final rules = _Rules();
      await _pump(tester, rules: rules, suggestions: false);
      expect(find.byKey(const ValueKey('picker-sort')), findsOneWidget);
      expect(_titles(tester), expected);
      expect(_anyMarker, findsNothing);
      expect(rules.calls, isEmpty);
    });

    testWidgets('with no rules applied', (tester) async {
      final expected = await baseline(tester, suggested: true);

      final rules = _Rules();
      final harness = await _pump(tester, rules: rules);
      harness.withRules.value = false;
      await tester.pumpAndSettle();
      await _chooseSuggested(tester);
      expect(_titles(tester), expected);
      expect(_anyMarker, findsNothing);
      expect(rules.calls, isEmpty);
    });

    testWidgets('with a sort other than Suggested', (tester) async {
      final expected = await baseline(tester, suggested: false);
      expect(expected, _plain);

      final rules = _Rules();
      await _pump(tester, rules: rules);
      expect(_titles(tester), expected);
      // Suggested, then back to a plain sort.
      await _chooseSuggested(tester);
      expect(_titles(tester), _marked);
      await _chooseTitleSort(tester);
      expect(_titles(tester), expected);
      expect(_anyMarker, findsNothing);
      expect(rules.calls, hasLength(1));
    });
  });

  testWidgets('each new position or revision checks once; a rebuild with '
      'neither checks nothing', (tester) async {
    final rules = _Rules();
    final harness = await _pump(tester, rules: rules);
    await _chooseSuggested(tester);
    expect(rules.calls, hasLength(1));

    // A rebuild with the same revision and position (a new closure).
    harness.withRules.value = false;
    harness.withRules.value = true;
    await tester.pumpAndSettle();
    expect(rules.calls, hasLength(1));

    // An add moves the position: the ranking and the check run once.
    final moved = PickerProgramContext(
      programId: 'prog',
      position: SuggestionPosition.atEnd([
        ProgramSlot(id: 's0', position: 0, danceId: 'p1'),
        ProgramSlot(id: 's1', position: 1, danceId: 'b'),
      ]),
    );
    harness.context.value = moved;
    await tester.pumpAndSettle();
    expect(rules.calls, hasLength(2));
    expect(rules.calls.last.$1, moved.position);
    expect(_titles(tester), _marked);

    // The rules, or what they read, changed: checked again, once.
    harness.revision.value = 1;
    await tester.pumpAndSettle();
    expect(rules.calls, hasLength(3));
    expect(_titles(tester), _marked);
  });

  testWidgets('with inEveryOrder a plain sort is marked and ordered too, and '
      'without it, it is not', (tester) async {
    final rules = _Rules();
    await _pump(tester, rules: rules, inEveryOrder: true);
    // Alpha, Bravo unmarked; the petronellas last, in plain order.
    expect(_titles(tester), [
      'Alpha',
      'Bravo',
      'Apple Petronella',
      'Petronella One',
    ]);
    expect(_marker('p2'), findsOneWidget);
    expect(_marker('a'), findsNothing);
    expect(rules.calls, hasLength(1));
  });

  testWidgets('a check that fails leaves the ranking unmarked', (tester) async {
    final rules = _Rules()..fail = true;
    await _pump(tester, rules: rules);
    await _chooseSuggested(tester);
    expect(_titles(tester), _ranked);
    expect(_anyMarker, findsNothing);
  });
}
