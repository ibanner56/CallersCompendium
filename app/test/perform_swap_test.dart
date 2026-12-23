import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/collection_facets_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/settings_keys.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/screens/perform_walkthrough_overlay.dart';
import 'package:compendium_app/src/screens/perform_swap_sheet.dart';
import 'package:compendium_app/src/screens/settings/perform_swap_defaults_screen.dart';
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_app/src/theme/app_spacing.dart';
import 'package:compendium_app/src/utils/perform_route_observer.dart';
import 'package:compendium_app/src/widgets/command_palette.dart'
    show performRouteName;

import 'support/test_repositories.dart';
import 'support/fake_wakelock.dart';
import 'support/l10n_harness.dart';
import 'support/real_fonts.dart';

/// Perform's **Swap a dance** (#2346): Swap on the dance being called and on
/// upcoming dances, the swap sheet's Keep items and results, and what a pick
/// does to the program.
final _now = DateTime.utc(2026, 1, 1);
final _renderer = FigureRenderer(contraTaxonomy);

Figure _fig(String move, int beats) =>
    testFigure(move: move, params: {'beats': beats});

/// A 64-beat contra: circle and hey in A1/A2, balance and swing in B1, long
/// lines and allemande in B2.
final _figures = [
  _fig('circle', 16),
  _fig('hey', 16),
  _fig('balance', 4),
  _fig('swing', 12),
  _fig('long_lines', 8),
  _fig('allemande', 8),
];

Dance _dance(
  String id,
  String title, {
  DanceForm form = DanceForm.contra,
  FormationShape shape = FormationShape.becketCw,
  String? level = DifficultyLevel.intermediateId,
  List<Figure>? figures,
}) => Dance(
  id: id,
  title: title,
  form: form,
  formation: Formation(shape),
  difficultyLevelId: level,
  figures: figures ?? _figures,
  status: DanceStatus.active,
  createdAt: _now,
  updatedAt: _now,
);

/// The collection: the program's dances, and candidates that each fail one
/// Keep item but [_match], which keeps them all.
final _match = _dance('match', 'Match Reel', level: DifficultyLevel.beginnerId);
final _harder = _dance(
  'harder',
  'Harder Reel',
  level: DifficultyLevel.advancedId,
);
final _improper = _dance(
  'improper',
  'Improper Reel',
  shape: FormationShape.dupleImproper,
  level: DifficultyLevel.beginnerId,
);
final _noHey = _dance(
  'nohey',
  'No Hey Reel',
  level: DifficultyLevel.beginnerId,
  figures: [
    _fig('circle', 16),
    _fig('do_si_do', 16),
    _fig('balance', 4),
    _fig('swing', 12),
    _fig('long_lines', 8),
    _fig('allemande', 8),
  ],
);
final _alt = _dance(
  'alt',
  'Backup Jig',
  shape: FormationShape.dupleImproper,
  level: DifficultyLevel.advancedId,
);

final _played = DateTime.utc(2025, 12, 31, 20);

/// earlier (performed) · current · current's alternate · note · break ·
/// upcoming · upcoming performed.
List<ProgramSlot> _slots() => [
  ProgramSlot(id: 's0', position: 0, danceId: 'd0', performedAt: _played),
  ProgramSlot(
    id: 's1',
    position: 1,
    danceId: 'd1',
    text: 'band: slow reel',
    guestCaller: 'Sam',
    walkthroughMinutes: 3,
    danceMinutes: 9,
  ),
  ProgramSlot(id: 's1-alt', position: 2, danceId: 'alt', isAlt: true),
  ProgramSlot(id: 's2', position: 3, text: 'Announce the potluck'),
  ProgramSlot(id: 's3', position: 4, text: Program.breakSlotText),
  ProgramSlot(id: 's4', position: 5, danceId: 'd4'),
  ProgramSlot(id: 's5', position: 6, danceId: 'd5', performedAt: _played),
];

Program _program([List<ProgramSlot>? slots]) => Program(
  id: 'p1',
  title: 'Spring Dance',
  slots: slots ?? _slots(),
  createdAt: _now,
  updatedAt: _now,
);

final _programDances = [
  _dance('d0', 'Opener'),
  _dance('d1', 'Current Reel'),
  _dance('d4', 'Upcoming Reel'),
  _dance('d5', 'Played Reel'),
];

typedef _Harness = ({List<Program> persisted, CompendiumRepositories repos});

/// Program Perform on the current slot `s1` (group 1), with an adjust sheet
/// whose pickers search a real repository.
Future<_Harness> _pump(
  WidgetTester tester, {
  Program? program,
  List<Dance>? programDances,
  List<Dance>? extra,
  int initialGroup = 1,
  Object? storedDefaults,
  Set<String> hiddenFacets = const {},
  SettingsRepository Function(CompendiumDatabase db)? settings,
  DialectsByForm? dialects,
  Future<PerformAdjustmentResult?> Function(Program before, Program updated)?
  onProgramChanged,
  bool pushed = false,
  Program? history,
  Size size = const Size(1400, 2400),
  double textScale = 1,
  Locale? locale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = openWidgetTestDatabase();
  final repos = CompendiumRepositories(
    db,
    contraTaxonomy,
    settings: settings?.call(db),
  );
  for (final d in [
    ...(programDances ?? _programDances),
    ...(extra ?? [_match, _harder, _improper, _noHey, _alt]),
  ]) {
    await repos.dances.create(d);
  }
  if (history != null) await repos.programs.create(history);
  if (storedDefaults != null) {
    await repos.settings.set(kPerformSwapDefaultsKey, storedDefaults);
  }
  final data = await CollectionData.load(repos);
  final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(notifier.dispose);
  final byForm = ValueNotifier<DialectsByForm>(
    dialects ?? DialectsByForm.all(Dialect.larksRobins),
  );
  addTearDown(byForm.dispose);
  final hidden = ValueNotifier<Set<String>>(hiddenFacets);
  addTearDown(hidden.dispose);
  final persisted = <Program>[];
  final perform = PerformProgramScreen(
    program: program ?? _program(),
    data: data,
    renderer: _renderer,
    initialGroup: initialGroup,
    onProgramChanged: (before, updated) async {
      persisted.add(updated);
      return onProgramChanged?.call(before, updated);
    },
  );
  await tester.pumpWidget(
    MaterialApp(
      navigatorObservers: [PerformRouteObserver()],
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: RepositoriesScope(
          repositories: repos,
          child: CollectionFacetsScope(
            notifier: hidden,
            child: dialects == null
                ? ActiveDialectScope(notifier: notifier, child: child!)
                : ActiveDialectScope.byForm(dialects: byForm, child: child!),
          ),
        ),
      ),
      home: pushed
          ? Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  key: const ValueKey('open-perform'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: performRouteName),
                      builder: (_) => perform,
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            )
          : perform,
    ),
  );
  await tester.pumpAndSettle();
  if (pushed) await _tap(tester, find.byKey(const ValueKey('open-perform')));
  return (persisted: persisted, repos: repos);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openAdjust(WidgetTester tester) =>
    _tap(tester, find.byKey(const ValueKey('perform-adjust')));

Finder _inSwap(Finder matching) => find.descendant(
  of: find.byKey(const ValueKey('adjust-swap-sheet')),
  matching: matching,
);

Finder _tile(String id) => _inSwap(find.byKey(ValueKey('picker-tile-$id')));

Finder _pick(String id) => _inSwap(find.byKey(ValueKey('picker-add-$id')));

FilterChip _chip(WidgetTester tester, String key) =>
    tester.widget<FilterChip>(_inSwap(find.byKey(ValueKey(key))));

/// Settings whose reads of the Swap a dance defaults wait for [release].
class _HeldSwapSettings extends SettingsRepository {
  _HeldSwapSettings(super.db);

  final release = Completer<void>();

  @override
  Future<Object?> get(String key) async {
    if (key == kPerformSwapDefaultsKey) await release.future;
    return super.get(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(installFakeWakelock);

  testWidgets('a result\'s ×N chip explains the count, swaps nothing in and '
      'offers no way to Settings over Perform (#3101)', (tester) async {
    final harness = await _pump(
      tester,
      pushed: true,
      history: Program(
        id: 'past',
        title: 'Past',
        slots: [ProgramSlot(id: 'past-s', position: 0, danceId: 'match')],
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    await _openAdjust(tester);
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    await _tap(
      tester,
      _inSwap(find.byKey(const ValueKey('called-count-match'))),
    );
    expect(find.text('About calling history'), findsOneWidget);
    expect(find.text('Calling history settings'), findsNothing);
    await _tap(tester, find.text('Close'));
    expect(find.byKey(const ValueKey('adjust-swap-sheet')), findsOneWidget);
    expect(harness.persisted, isEmpty);
  });

  group('where Swap is offered', () {
    testWidgets('on the current dance and every upcoming dance not marked '
        'performed; never on a note, a break, an earlier slot or a performed '
        'one', (tester) async {
      await _pump(tester);
      await _openAdjust(tester);

      expect(find.byKey(const ValueKey('adjust-swap-current')), findsOneWidget);
      expect(find.byKey(const ValueKey('adjust-swap-s4')), findsOneWidget);
      for (final id in ['s0', 's1', 's2', 's3', 's5']) {
        expect(
          find.byKey(ValueKey('adjust-swap-$id')),
          findsNothing,
          reason: id,
        );
      }
      expect(
        tester.getSemantics(find.byKey(const ValueKey('adjust-swap-s4'))),
        isSemantics(
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
          tooltip: 'Swap Upcoming Reel',
        ),
      );
    });

    testWidgets('not on the current dance once it is marked performed', (
      tester,
    ) async {
      await _pump(tester);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-mark-performed')));
      expect(find.byKey(const ValueKey('adjust-swap-current')), findsNothing);
    });

    testWidgets('not on a shown alternate whose planned dance is marked '
        'performed', (tester) async {
      final slots = _slots();
      slots[1] = slots[1].copyWith(performedAt: _played);
      await _pump(tester, program: _program(slots));
      await _tap(tester, find.byKey(const ValueKey('perform-alt-swap')));
      expect(find.text('Backup Jig'), findsWidgets);
      await _openAdjust(tester);
      expect(find.byKey(const ValueKey('adjust-swap-current')), findsNothing);
    });

    testWidgets('not on an upcoming dance moved above the current one', (
      tester,
    ) async {
      // Current s1, then s4 and s6 upcoming; move the current dance down past
      // s4, which then comes before it.
      await _pump(
        tester,
        program: _program([
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's4', position: 1, danceId: 'd4'),
          ProgramSlot(id: 's6', position: 2, danceId: 'match'),
        ]),
        initialGroup: 0,
      );
      await _openAdjust(tester);
      expect(find.byKey(const ValueKey('adjust-swap-s4')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('adjust-move-down-0')));
      expect(find.byKey(const ValueKey('adjust-swap-s4')), findsNothing);
      expect(find.byKey(const ValueKey('adjust-swap-s6')), findsOneWidget);
    });
  });

  group('the swap sheet', () {
    testWidgets('opens already searched from the default Keep items, with '
        'the slot\'s alternates first', (tester) async {
      await _pump(tester);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));

      // Same formation, this level or easier, not already in the program.
      expect(_chip(tester, 'swap-keep-formation').selected, isTrue);
      expect(_chip(tester, 'swap-keep-level').selected, isTrue);
      expect(_chip(tester, 'swap-keep-not-in-program').selected, isTrue);
      // An all-contra program: no Same type.
      expect(
        _inSwap(find.byKey(const ValueKey('swap-keep-type'))),
        findsNothing,
      );

      expect(_tile('match'), findsOneWidget);
      expect(_tile('nohey'), findsOneWidget);
      expect(_tile('harder'), findsNothing, reason: 'harder than this level');
      expect(_tile('improper'), findsNothing, reason: 'another formation');
      expect(_tile('d4'), findsNothing, reason: 'already in the program');
      expect(_tile('d1'), findsNothing, reason: 'the dance being swapped');

      // The alternate matches no Keep item but heads the list.
      final alternates = _inSwap(
        find.byKey(const ValueKey('picker-pinned-heading')),
      );
      final results = _inSwap(
        find.byKey(const ValueKey('picker-results-heading')),
      );
      expect(alternates, findsOneWidget);
      expect(
        find.descendant(of: alternates, matching: find.text('Your alternates')),
        findsOneWidget,
      );
      expect(_tile('alt'), findsOneWidget);
      final altY = tester.getTopLeft(_tile('alt')).dy;
      expect(tester.getTopLeft(alternates).dy, lessThan(altY));
      expect(altY, lessThan(tester.getTopLeft(results).dy));
      expect(
        tester.getTopLeft(results).dy,
        lessThan(tester.getTopLeft(_tile('match')).dy),
      );
    });

    testWidgets('results update as Keep items change, with no Search button', (
      tester,
    ) async {
      await _pump(tester);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));

      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-formation'))),
      );
      expect(_tile('improper'), findsOneWidget);
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-level'))),
      );
      expect(_tile('harder'), findsOneWidget);
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-not-in-program'))),
      );
      expect(_tile('d4'), findsOneWidget);
      expect(_tile('d1'), findsNothing, reason: 'never its own replacement');

      // Keep the hey: the dance without one drops out.
      expect(_tile('nohey'), findsOneWidget);
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-figure-1'))),
      );
      expect(_tile('nohey'), findsNothing);
      expect(_tile('match'), findsOneWidget);
    });

    testWidgets('never lists the dance being swapped, as a result or under '
        'Your alternates, whatever the Keep items', (tester) async {
      // An alternate that holds the slot's own dance.
      final slots = _slots()
        ..insert(
          3,
          ProgramSlot(id: 's1-dup', position: 3, danceId: 'd1', isAlt: true),
        );
      await _pump(tester, program: _program(slots));
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      for (final key in [
        'swap-keep-formation',
        'swap-keep-level',
        'swap-keep-not-in-program',
      ]) {
        await _tap(tester, _inSwap(find.byKey(ValueKey(key))));
        expect(_chip(tester, key).selected, isFalse, reason: key);
      }
      expect(_tile('d4'), findsOneWidget, reason: 'every Keep item is off');
      expect(_tile('alt'), findsOneWidget);
      expect(_tile('d1'), findsNothing);
    });

    testWidgets('leaves an alternate already marked performed out of Your '
        'alternates', (tester) async {
      // s1's group: the planned dance, an alternate already called, and one
      // not yet called. Both alternates fail the default Keep items and are
      // in the program, so only Your alternates could list either.
      final slots = _slots();
      final altAt = slots.indexWhere((s) => s.id == 's1-alt');
      slots[altAt] = slots[altAt].copyWith(performedAt: _played);
      slots.insert(
        altAt + 1,
        ProgramSlot(
          id: 's1-alt2',
          position: altAt + 1,
          danceId: 'harder',
          isAlt: true,
        ),
      );
      await _pump(tester, program: _program(slots));
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));

      expect(
        _inSwap(find.byKey(const ValueKey('picker-pinned-heading'))),
        findsOneWidget,
      );
      expect(_tile('harder'), findsOneWidget, reason: 'not yet called');
      expect(_tile('alt'), findsNothing, reason: 'already called');
    });

    testWidgets('a kept figure offers In the same phrase and With what comes '
        'before it', (tester) async {
      await _pump(
        tester,
        extra: [
          _match,
          // A hey in B1, not A2.
          _dance(
            'latehey',
            'Late Hey Reel',
            level: DifficultyLevel.beginnerId,
            figures: [
              _fig('circle', 16),
              _fig('do_si_do', 16),
              _fig('hey', 16),
              _fig('long_lines', 8),
              _fig('allemande', 8),
            ],
          ),
        ],
      );
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-figure-1'))),
      );
      expect(_tile('latehey'), findsOneWidget);

      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-same-phrase-1'))),
      );
      expect(_tile('latehey'), findsNothing, reason: 'its hey is in B1');
      expect(_tile('match'), findsOneWidget);

      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-same-phrase-1'))),
      );
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-with-before-1'))),
      );
      expect(
        _tile('latehey'),
        findsNothing,
        reason: 'its hey follows a do si do',
      );
      expect(_tile('match'), findsOneWidget);
    });

    testWidgets('More filters shows the same criteria in the panels, '
        'editable', (tester) async {
      await _pump(tester);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-figure-1'))),
      );
      expect(
        _inSwap(find.byKey(const ValueKey('picker-search'))),
        findsNothing,
      );

      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-more-filters'))),
      );
      expect(
        _inSwap(find.byKey(const ValueKey('picker-search'))),
        findsOneWidget,
      );
      // The Filters panel opens, with this dance's formation and the levels
      // at or below its own selected.
      final formation = _inSwap(
        find.byKey(const ValueKey('formation-becketCw')),
      );
      expect(tester.widget<FilterChip>(formation).selected, isTrue);
      final easier = _inSwap(find.byKey(const ValueKey('level-beginner')));
      expect(tester.widget<FilterChip>(easier).selected, isTrue);
      expect(
        tester
            .widget<FilterChip>(
              _inSwap(find.byKey(const ValueKey('level-advanced'))),
            )
            .selected,
        isFalse,
      );
      // The chips that live in the panels are put away; not-in-program stays.
      expect(
        _inSwap(find.byKey(const ValueKey('swap-keep-formation'))),
        findsNothing,
      );
      expect(
        _inSwap(find.byKey(const ValueKey('swap-keep-not-in-program'))),
        findsOneWidget,
      );

      // Editable: drop the formation in the panel.
      expect(_tile('improper'), findsNothing);
      await _tap(tester, formation);
      expect(_tile('improper'), findsOneWidget);

      // The kept hey is an Advanced row.
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('picker-advanced-panel'))),
      );
      expect(_inSwap(find.textContaining('hey')), findsWidgets);
      expect(_tile('nohey'), findsNothing);
    });

    testWidgets('a Keep change keeps the sort the caller picked', (
      tester,
    ) async {
      await _pump(tester);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      double top(String id) => tester.getTopLeft(_tile(id)).dy;
      expect(top('match'), lessThan(top('nohey')), reason: 'by title, A–Z');
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('picker-sort-direction'))),
      );
      expect(top('nohey'), lessThan(top('match')), reason: 'Z–A');

      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-formation'))),
      );
      expect(_tile('improper'), findsOneWidget, reason: 'searched again');
      expect(top('nohey'), lessThan(top('match')), reason: 'still Z–A');
    });

    testWidgets('after More filters, Not already in tonight\'s program changes '
        'only the dances left out, keeping the panel edits', (tester) async {
      await _pump(tester);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-more-filters'))),
      );
      final formation = _inSwap(
        find.byKey(const ValueKey('formation-becketCw')),
      );
      await _tap(tester, formation);
      expect(_tile('improper'), findsOneWidget);
      expect(_tile('d4'), findsNothing);

      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-not-in-program'))),
      );
      expect(_tile('d4'), findsOneWidget);
      expect(tester.widget<FilterChip>(formation).selected, isFalse);
      expect(_tile('improper'), findsOneWidget, reason: 'the edit is kept');
    });
  });

  group('picking a replacement', () {
    testWidgets('with the defaults, two taps swap the dance being called: it '
        'keeps its note, guest caller and lengths, the old dance becomes its '
        'alternate, and Undo restores the slot exactly', (tester) async {
      final h = await _pump(tester);
      await _openAdjust(tester);

      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      await _tap(tester, _pick('match'));

      expect(find.byKey(const ValueKey('adjust-swap-sheet')), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('adjust-done')));

      final swapped = h.persisted.single;
      final slot = swapped.slots.firstWhere((s) => s.id == 's1');
      expect(slot.danceId, 'match');
      expect(slot.text, 'band: slow reel');
      expect(slot.guestCaller, 'Sam');
      expect(slot.walkthroughMinutes, 3);
      expect(slot.danceMinutes, 9);
      final group = swapped.grouped.firstWhere((g) => g.primary.id == 's1');
      expect(group.alternates.map((s) => s.danceId), ['d1', 'alt']);
      expect(group.alternates.first.performedAt, isNull);
      // Perform stays on the slot, now showing the new dance.
      expect(find.text('Match Reel'), findsWidgets);
      expect(find.text('Slot 2 of 6'), findsOneWidget);

      await _tap(tester, find.text('Undo'));
      expect(h.persisted.last.slots, _slots());
    });

    // A swap keeps the slot but changes the dance on it: another card, so
    // the open walkthrough closes rather than switching to the new dance's
    // (#3117 F6).
    testWidgets('swapping the dance being called closes an open walkthrough', (
      tester,
    ) async {
      await _pump(
        tester,
        programDances: [
          for (final d in _programDances)
            d.id == 'd1' ? d.copyWith(walkthrough: 'A1: circle left.') : d,
        ],
        extra: [
          _match.copyWith(walkthrough: 'A1: hey for four.'),
          _harder,
          _improper,
          _noHey,
          _alt,
        ],
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('perform-walkthrough-toggle')),
      );
      expect(find.text('A1: circle left.'), findsOneWidget);

      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      await _tap(tester, _pick('match'));
      await _tap(tester, find.byKey(const ValueKey('adjust-done')));

      expect(find.text('Slot 2 of 6'), findsOneWidget);
      expect(find.byType(PerformWalkthroughOverlay), findsNothing);
      expect(find.text('A1: hey for four.'), findsNothing);
    });

    testWidgets('calling history does not count the swapped-out dance', (
      tester,
    ) async {
      final h = await _pump(tester);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      await _tap(tester, _pick('match'));
      await _tap(tester, find.byKey(const ValueKey('adjust-done')));

      await h.repos.programs.create(h.persisted.single);
      final data = await CollectionData.load(h.repos);
      int calls(String id) =>
          data.callCounts[id]?.countFor(false, requireEventDate: false) ?? 0;
      expect(calls('match'), 1);
      expect(calls('d1'), 0, reason: 'kept as an unmarked alternate');
      expect(calls('d4'), 1, reason: 'the history is read at all');
    });

    testWidgets('on a shown alternate, choosing the planned dance counts '
        'that dance and not the alternate bailed on', (tester) async {
      final h = await _pump(tester);
      await _tap(tester, find.byKey(const ValueKey('perform-alt-swap')));
      expect(find.text('Backup Jig'), findsWidgets);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      // The planned dance is one of Your alternates here.
      await _tap(tester, _pick('d1'));
      await _tap(tester, find.byKey(const ValueKey('adjust-done')));

      final group = h.persisted.single.slots.take(3).toList();
      expect(group.map((s) => s.id), ['s0', 's1-alt', 's1']);
      expect(group[1].danceId, 'd1');
      expect(group[1].isAlt, isFalse);
      expect(group[2].danceId, 'alt');
      expect(group[2].isAlt, isTrue);

      await h.repos.programs.create(h.persisted.single);
      final data = await CollectionData.load(h.repos);
      int calls(String id) =>
          data.callCounts[id]?.countFor(false, requireEventDate: false) ?? 0;
      expect(calls('d1'), 1);
      expect(calls('alt'), 0, reason: 'bailed on: an unmarked alternate');
    });

    testWidgets('choosing one of Your alternates trades the two dances', (
      tester,
    ) async {
      final h = await _pump(tester);
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
      await _tap(tester, _pick('alt'));
      await _tap(tester, find.byKey(const ValueKey('adjust-done')));

      final slots = h.persisted.single.slots;
      expect(slots.firstWhere((s) => s.id == 's1').danceId, 'alt');
      expect(slots.firstWhere((s) => s.id == 's1-alt').danceId, 'd1');
      expect(slots, hasLength(_slots().length));
    });

    testWidgets('swapping an upcoming dance leaves the current slot and '
        'Perform\'s place unchanged', (tester) async {
      final h = await _pump(tester);
      expect(find.text('Current Reel'), findsWidgets);
      expect(find.text('Slot 2 of 6'), findsOneWidget);

      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-s4')));
      await _tap(tester, _pick('match'));
      await _tap(tester, find.byKey(const ValueKey('adjust-done')));

      final slots = h.persisted.single.slots;
      expect(slots.firstWhere((s) => s.id == 's4').danceId, 'match');
      expect(
        slots.firstWhere((s) => s.id == 's1'),
        _slots().firstWhere((s) => s.id == 's1'),
      );
      expect(find.text('Current Reel'), findsWidgets);
      expect(find.text('Upcoming Reel'), findsNothing);
      expect(find.text('Slot 2 of 6'), findsOneWidget);
    });
  });

  testWidgets('a Filters section hidden in Settings is not offered as a Keep '
      'item and adds no criterion', (tester) async {
    await _pump(tester, hiddenFacets: {CollectionFacetIds.formation});
    await _openAdjust(tester);
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    expect(
      _inSwap(find.byKey(const ValueKey('swap-keep-formation'))),
      findsNothing,
    );
    expect(_chip(tester, 'swap-keep-level').selected, isTrue);
    expect(_tile('improper'), findsOneWidget, reason: 'another formation');
    expect(_tile('harder'), findsNothing, reason: 'level is still kept');
  });

  testWidgets('a second tap on Swap while the defaults are read opens one '
      'sheet', (tester) async {
    late _HeldSwapSettings held;
    await _pump(tester, settings: (db) => held = _HeldSwapSettings(db));
    await _openAdjust(tester);
    final swap = find.byKey(const ValueKey('adjust-swap-current'));
    await tester.ensureVisible(swap);
    await tester.pumpAndSettle();
    await tester.tap(swap);
    await tester.pump();
    await tester.tap(swap);
    await tester.pump();
    held.release.complete();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('adjust-swap-sheet'), skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('an upcoming dance of another type is named in its own type\'s '
      'dialect', (tester) async {
    final slots = _slots();
    slots[5] = ProgramSlot(id: 's4', position: 5, danceId: 'sq');
    await _pump(
      tester,
      program: _program(slots),
      extra: [
        _dance('sq', 'Square Hey', form: DanceForm.square),
        _match,
      ],
      dialects: DialectsByForm({
        DanceForm.contra: Dialect.larksRobins,
        DanceForm.square: Dialect.larksRobins.copyWith(
          moves: {'hey': 'grand weave'},
        ),
      }),
    );
    await _openAdjust(tester);
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-s4')));
    expect(
      _inSwap(
        find.descendant(
          of: find.byKey(const ValueKey('swap-keep-figure-1')),
          matching: find.textContaining('grand weave'),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a refused swap leaves a later adjustment, still being written, '
      'on screen, and offers no Undo', (tester) async {
    final firstWrite = Completer<PerformAdjustmentResult?>();
    var writes = 0;
    final h = await _pump(
      tester,
      onProgramChanged: (_, _) =>
          writes++ == 0 ? firstWrite.future : Future.value(),
    );
    // A: swap the dance being called.
    await _openAdjust(tester);
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    await _tap(tester, _pick('match'));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));
    expect(find.text('Match Reel'), findsWidgets);
    // B, while A's write is held: add a note after the current slot.
    await _openAdjust(tester);
    await tester.enterText(
      find.byKey(const ValueKey('adjust-note-field')),
      'Announce the raffle',
    );
    await _tap(tester, find.byKey(const ValueKey('adjust-add-note')));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));
    expect(find.text('Slot 2 of 7'), findsOneWidget);
    expect(find.byKey(const ValueKey('perform-adjusted-undo')), findsOneWidget);

    // A is refused: the program as stored is the one Perform opened with.
    firstWrite.complete(PerformAdjustmentResult.refused(_program()));
    await tester.pumpAndSettle();

    expect(find.text('Current Reel'), findsWidgets, reason: 'no swap');
    expect(find.text('Slot 2 of 7'), findsOneWidget, reason: 'B stays');
    expect(find.byKey(const ValueKey('perform-swap-refused')), findsOneWidget);
    expect(find.byKey(const ValueKey('perform-adjusted-undo')), findsNothing);
    expect(h.persisted, hasLength(2));
  });

  testWidgets('an edit made in a sheet opened before a refusal landed '
      'does not bring the refused swap back, and keeps the other device\'s '
      'changes', (tester) async {
    final firstWrite = Completer<PerformAdjustmentResult?>();
    var writes = 0;
    final h = await _pump(
      tester,
      onProgramChanged: (_, _) =>
          writes++ == 0 ? firstWrite.future : Future.value(),
    );
    // A: swap the dance being called; its write is held.
    await _openAdjust(tester);
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    await _tap(tester, _pick('match'));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));
    // The sheet opens again on the swapped program.
    await _openAdjust(tester);
    // A is refused while it is open: another device marked s4 performed.
    final mark = DateTime.utc(2026, 1, 1, 21);
    final stored = _program([
      for (final slot in _slots())
        slot.id == 's4' ? slot.copyWith(performedAt: mark) : slot,
    ]);
    firstWrite.complete(PerformAdjustmentResult.refused(stored));
    await tester.pumpAndSettle();
    // B, in the sheet opened before the refusal: add a note.
    await tester.enterText(
      find.byKey(const ValueKey('adjust-note-field')),
      'Announce the raffle',
    );
    await _tap(tester, find.byKey(const ValueKey('adjust-add-note')));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));

    expect(h.persisted, hasLength(2));
    final b = h.persisted.last;
    expect(b.slots.firstWhere((s) => s.id == 's1').danceId, 'd1');
    expect(b.slots.where((s) => s.danceId == 'match'), isEmpty);
    expect(b.slots.firstWhere((s) => s.id == 's4').performedAt, mark);
    expect(b.slots.where((s) => s.text == 'Announce the raffle'), hasLength(1));
    expect(find.text('Current Reel'), findsWidgets);
  });

  testWidgets('a performed mark made in a sheet opened before a refusal '
      'landed is not put on the dance the refusal brought back', (
    tester,
  ) async {
    final firstWrite = Completer<PerformAdjustmentResult?>();
    var writes = 0;
    final h = await _pump(
      tester,
      onProgramChanged: (_, _) =>
          writes++ == 0 ? firstWrite.future : Future.value(),
    );
    // A: swap the dance being called; its write is held.
    await _openAdjust(tester);
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    await _tap(tester, _pick('match'));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));
    // The sheet opens again on the swapped program.
    await _openAdjust(tester);
    // A is refused while it is open: another device changed s4.
    final stored = _program([
      for (final slot in _slots())
        slot.id == 's4'
            ? slot.copyWith(performedAt: DateTime.utc(2026, 1, 1, 21))
            : slot,
    ]);
    firstWrite.complete(PerformAdjustmentResult.refused(stored));
    await tester.pumpAndSettle();
    // B, in the sheet opened before the refusal: mark the dance being
    // called, which that sheet still shows as the swapped-in one, performed.
    await _tap(tester, find.byKey(const ValueKey('adjust-mark-performed')));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));

    // Nothing is sent for B: s1 holds d1 again, not the dance B was marking.
    expect(h.persisted, hasLength(1));
    expect(find.byKey(const ValueKey('perform-swap-refused')), findsOneWidget);
    expect(find.byKey(const ValueKey('perform-adjusted-undo')), findsNothing);
  });

  testWidgets('a stale-sheet edit refused on screen keeps the Undo of the '
      'earlier, saved adjustment', (tester) async {
    final firstWrite = Completer<PerformAdjustmentResult?>();
    var writes = 0;
    final h = await _pump(
      tester,
      onProgramChanged: (_, _) =>
          writes++ == 0 ? firstWrite.future : Future.value(),
    );
    // A: add a note; its write is held.
    await _openAdjust(tester);
    await tester.enterText(
      find.byKey(const ValueKey('adjust-note-field')),
      'Announce the raffle',
    );
    await _tap(tester, find.byKey(const ValueKey('adjust-add-note')));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));
    // B's sheet opens before A's write comes back.
    await _openAdjust(tester);
    // A was saved on top of a change from another device, which gave the
    // dance being called another dance.
    final stored = _program([
      for (final slot in h.persisted.single.slots)
        slot.id == 's1' ? slot.copyWith(danceId: 'd4') : slot,
    ]);
    firstWrite.complete(PerformAdjustmentResult.newer(stored));
    await tester.pumpAndSettle();
    // B, in the sheet opened before that: mark the dance being called
    // performed, which would land on the other device's dance.
    await _tap(tester, find.byKey(const ValueKey('adjust-mark-performed')));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));

    expect(h.persisted, hasLength(1));
    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).first),
    );
    expect(find.text(l10n.performSwapRefused), findsOneWidget);
    // A's Undo is still offered with the message.
    expect(find.byKey(const ValueKey('perform-adjusted-undo')), findsOneWidget);
  });

  testWidgets('a swap refused after Perform has closed takes down the Undo '
      'prompt and says so on the screen Perform was opened from, leaving that '
      'screen\'s own messages alone', (tester) async {
    final write = Completer<PerformAdjustmentResult?>();
    await _pump(tester, pushed: true, onProgramChanged: (_, _) => write.future);
    await _openAdjust(tester);
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    await _tap(tester, _pick('match'));
    await _tap(tester, find.byKey(const ValueKey('adjust-done')));
    await _tap(tester, find.byKey(const ValueKey('perform-program-exit')));
    final confirm = find.byKey(const ValueKey('perform-exit-confirm'));
    if (confirm.evaluate().isNotEmpty) await _tap(tester, confirm);
    expect(find.byType(PerformProgramScreen), findsNothing);
    expect(find.byKey(const ValueKey('perform-adjusted-undo')), findsOneWidget);
    // The screen Perform was opened from has a message of its own queued.
    final messenger = tester.state<ScaffoldMessengerState>(
      find.byType(ScaffoldMessenger),
    );
    messenger.showSnackBar(
      const SnackBar(key: ValueKey('summary-own'), content: Text('Saved')),
    );

    write.complete(PerformAdjustmentResult.refused(_program()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('perform-adjusted-undo')), findsNothing);
    expect(find.byKey(const ValueKey('summary-own')), findsOneWidget);
    messenger.hideCurrentSnackBar();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-swap-refused')), findsOneWidget);
    expect(
      find.text(
        AppLocalizations.of(
          tester.element(find.byType(Scaffold).first),
        ).performSwapRefused,
      ),
      findsOneWidget,
    );
  });

  testWidgets('a Keep item turned off in Swap a dance defaults opens off', (
    tester,
  ) async {
    await _pump(
      tester,
      storedDefaults: {
        'version': 1,
        'keep': {'formation': false},
      },
    );
    await _openAdjust(tester);
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    expect(_chip(tester, 'swap-keep-formation').selected, isFalse);
    expect(_chip(tester, 'swap-keep-level').selected, isTrue);
    expect(_tile('improper'), findsOneWidget);
  });

  testWidgets('controls are 44 pt or larger, and Keep chips have '
      'screen-reader labels', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    await _openAdjust(tester);

    void atLeast44(Finder finder, String what) {
      final size = tester.getSize(finder);
      expect(
        size.height,
        greaterThanOrEqualTo(kPerformSwapMinTarget),
        reason: what,
      );
      expect(
        size.width,
        greaterThanOrEqualTo(kPerformSwapMinTarget),
        reason: what,
      );
    }

    atLeast44(
      find.byKey(const ValueKey('adjust-swap-current')),
      'Swap this dance',
    );
    atLeast44(find.byKey(const ValueKey('adjust-swap-s4')), 'row Swap');
    await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    await _tap(
      tester,
      _inSwap(find.byKey(const ValueKey('swap-keep-figure-1'))),
    );
    for (final key in [
      'swap-keep-formation',
      'swap-keep-level',
      'swap-keep-not-in-program',
      'swap-keep-figure-0',
      'swap-keep-figure-1',
      'swap-keep-same-phrase-1',
      'swap-keep-with-before-1',
      'swap-more-filters',
    ]) {
      atLeast44(_inSwap(find.byKey(ValueKey(key))), key);
    }
    atLeast44(_pick('match'), 'a result');

    expect(find.bySemanticsLabel('Keep hey in A2'), findsOneWidget);
    expect(find.bySemanticsLabel('Keep circle in A1'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Keep hey in the same phrase, A2'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Keep hey right after circle'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('^Same formation: ')), findsOneWidget);
    semantics.dispose();
  });

  group('English (ECD)', () {
    testWidgets('offers type, level, not-in-program and figures without '
        'refinements, and says so', (tester) async {
      final english = _dance(
        'e1',
        'English Air',
        form: DanceForm.ecd,
        shape: FormationShape.dupleMinor,
        level: DifficultyLevel.beginnerId,
        figures: [_fig('ecd_forward_and_back', 8), _fig('ecd_circle', 8)],
      );
      await _pump(
        tester,
        extra: [english, _match],
        program: _program([
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 'e', position: 1, danceId: 'e1'),
        ]),
        initialGroup: 0,
      );
      await _openAdjust(tester);
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-e')));

      expect(
        _inSwap(find.byKey(const ValueKey('swap-keep-formation'))),
        findsNothing,
      );
      expect(_chip(tester, 'swap-keep-type').selected, isTrue);
      expect(_chip(tester, 'swap-keep-level').selected, isTrue);
      expect(_chip(tester, 'swap-keep-not-in-program').selected, isTrue);
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-keep-figure-1'))),
      );
      expect(
        _inSwap(find.byKey(const ValueKey('swap-keep-same-phrase-1'))),
        findsNothing,
      );
      expect(
        _inSwap(find.byKey(const ValueKey('swap-keep-with-before-1'))),
        findsNothing,
      );
      expect(
        _inSwap(find.byKey(const ValueKey('swap-keep-english-note'))),
        findsOneWidget,
      );
    });
  });

  group('Keep chips (#3087)', () {
    // Whether chips share a row depends on real glyph widths, not the test
    // font's full-em boxes.
    setUpAll(registerBundledFonts);

    /// A program that mixes types, so Same type is offered: the contra being
    /// called, then an English dance.
    Program mixed() => _program([
      ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
      ProgramSlot(id: 'e', position: 1, danceId: 'e1'),
    ]);
    final english = _dance(
      'e1',
      'English Air',
      form: DanceForm.ecd,
      shape: FormationShape.dupleMinor,
      level: DifficultyLevel.beginnerId,
      figures: [_fig('ecd_forward_and_back', 8), _fig('ecd_circle', 8)],
    );
    const keys = [
      'swap-keep-type',
      'swap-keep-level',
      'swap-keep-formation',
      'swap-keep-not-in-program',
    ];

    Future<void> openSwap(
      WidgetTester tester, {
      double textScale = 1,
      Size size = const Size(360, 1600),
      Locale? locale,
    }) async {
      await _pump(
        tester,
        extra: [english, _match, _harder, _improper],
        program: mixed(),
        initialGroup: 0,
        size: size,
        textScale: textScale,
        locale: locale,
      );
      // On a phone, Adjust is in the More actions menu.
      if (find.byKey(const ValueKey('perform-adjust')).evaluate().isEmpty) {
        await _tap(tester, find.byKey(const ValueKey('perform-overflow-menu')));
        await _tap(tester, find.byKey(const ValueKey('perform-adjust-menu')));
      } else {
        await _openAdjust(tester);
      }
      await _tap(tester, find.byKey(const ValueKey('adjust-swap-current')));
    }

    Rect rectOf(WidgetTester tester, String key) =>
        tester.getRect(_inSwap(find.byKey(ValueKey(key))));

    testWidgets('short labels in the decided order, two even rows filling '
        'the width, More filters on a row of its own, values for screen '
        'readers, 48dp targets, and no filter row', (tester) async {
      final semantics = tester.ensureSemantics();
      await openSwap(tester);

      final labels = [
        for (final key in keys)
          tester
              .widget<Text>(
                find.descendant(
                  of: _inSwap(find.byKey(ValueKey(key))),
                  matching: find.byType(Text),
                ),
              )
              .data,
      ];
      expect(labels, [
        'Same type',
        'Same level or easier',
        'Same formation',
        'No repeats',
      ]);

      final [type, level, formation, noRepeats] = [
        for (final key in keys) rectOf(tester, key),
      ];
      final more = rectOf(tester, 'swap-more-filters');
      // Two rows of two, in order.
      expect(type.top, level.top);
      expect(formation.top, noRepeats.top);
      expect(formation.top, greaterThan(type.bottom - 1));
      expect(type.left, lessThan(level.left));
      expect(formation.left, lessThan(noRepeats.left));
      // Edge to edge: both rows, and More filters, span the same width.
      expect(type.left, formation.left);
      expect(more.left, type.left);
      expect(level.right, closeTo(noRepeats.right, 0.5));
      expect(more.right, closeTo(level.right, 0.5));
      expect(level.right, closeTo(360 - type.left, 0.5));
      for (final rect in [type, level, formation, noRepeats, more]) {
        expect(rect.height, greaterThanOrEqualTo(kMinInteractiveDimension));
      }

      expect(find.bySemanticsLabel('Same type: Contra'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Same level or easier: Intermediate'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Same formation: Becket')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel("No repeats: not already in tonight's program"),
        findsOneWidget,
      );
      // Keep already names what applies: no row of criteria in this view.
      expect(_inSwap(find.byKey(const ValueKey('criteria-row'))), findsNothing);
      expect(_inSwap(find.byType(InputChip)), findsNothing);
      semantics.dispose();
    });

    testWidgets('Settings lists the same four choices, named and ordered as '
        'the sheet names them', (tester) async {
      await openSwap(tester);
      final sheet = [
        for (final key in keys)
          tester
              .widget<Text>(
                find
                    .descendant(
                      of: _inSwap(find.byKey(ValueKey(key))),
                      matching: find.byType(Text),
                    )
                    .last,
              )
              .data,
      ];

      await tester.pumpWidget(
        MaterialApp(
          // A new app, not the Perform one updated in place.
          key: UniqueKey(),
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: openTestRepositories(),
            child: child!,
          ),
          home: const PerformSwapDefaultsScreen(),
        ),
      );
      await tester.pumpAndSettle();
      final tiles =
          tester
              .widgetList<SwitchListTile>(find.byType(SwitchListTile))
              .toList()
            ..sort(
              (a, b) => tester
                  .getTopLeft(find.byWidget(a))
                  .dy
                  .compareTo(tester.getTopLeft(find.byWidget(b)).dy),
            );
      expect([for (final t in tiles) (t.title! as Text).data], sheet);
      // No repeats says what it means underneath.
      expect(find.text("Not already in tonight's program"), findsOneWidget);
    });

    testWidgets('on a wide sheet all four share one row, filling it', (
      tester,
    ) async {
      await openSwap(tester, size: const Size(1000, 1600));
      final rects = [for (final key in keys) rectOf(tester, key)];
      expect({for (final r in rects) r.top}, hasLength(1));
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].left, greaterThan(rects[i - 1].left));
      }
      final more = rectOf(tester, 'swap-more-filters');
      expect(rects.first.left, closeTo(more.left, 0.5));
      expect(rects.last.right, closeTo(more.right, 0.5));
    });

    testWidgets('at a width where three would fit but not four, two rows of '
        'two, never three and one', (tester) async {
      await openSwap(tester, size: const Size(500, 1600));
      final natural = [
        for (final key in keys)
          tester
              .renderObject<RenderBox>(_inSwap(find.byKey(ValueKey(key))))
              .getMaxIntrinsicWidth(double.infinity),
      ];
      // What the sheet takes from the view's width besides the chips' row.
      final margin = 500 - rectOf(tester, 'swap-more-filters').width;
      // Room for the first three and their gaps, not for the fourth.
      final row = natural.take(3).reduce((a, b) => a + b) + 2 * AppSpacing.xs;
      expect(
        row + 1,
        lessThan(natural.reduce((a, b) => a + b) + 3 * AppSpacing.xs),
      );
      final width = row + 1 + margin;
      tester.view.physicalSize = Size(width, 1600);
      await tester.pumpAndSettle();
      final [type, level, formation, noRepeats] = [
        for (final key in keys) rectOf(tester, key),
      ];
      expect(type.top, level.top);
      expect(formation.top, noRepeats.top);
      expect(formation.top, greaterThan(type.top));
    });

    // Sizes where a label needs one more line only once the chip's own
    // padding is taken from its width, found by sweeping window widths.
    for (final (locale, scale, width) in [
      ('de', 1.5, 360.0),
      ('de', 2.0, 360.0),
      ('en', 2.0, 340.0),
      ('fr', 1.5, 340.0),
      ('nl', 1.5, 350.0),
    ]) {
      testWidgets('$locale at ${scale}x on ${width}dp: no Keep label is cut '
          'to fewer lines than it needs', (tester) async {
        await openSwap(
          tester,
          textScale: scale,
          size: Size(width, 1600),
          locale: Locale(locale),
        );
        expect(tester.takeException(), isNull);
        for (final key in keys) {
          final text = tester.renderObject<RenderParagraph>(
            find
                .descendant(
                  of: _inSwap(find.byKey(ValueKey(key))),
                  matching: find.byType(RichText),
                )
                .last,
          );
          expect(
            text.getMaxIntrinsicHeight(text.size.width),
            lessThanOrEqualTo(text.size.height + 0.5),
            reason: key,
          );
        }
      });
    }

    for (final width in [360.0, 576.0, 592.0, 600.0, 608.0, 624.0]) {
      testWidgets('at ${width}dp, turning a Keep chip off or on never moves '
          'the chips between one row and two, or its label', (tester) async {
        await openSwap(tester, size: Size(width, 1600));
        int rows() => {for (final key in keys) rectOf(tester, key).top}.length;
        final before = rows();
        final level = _inSwap(find.byKey(const ValueKey('swap-keep-level')));
        await tester.tap(level);
        await tester.pumpAndSettle();
        expect(rows(), before, reason: 'off at $width');
        final left = tester
            .getTopLeft(
              find.descendant(of: level, matching: find.byType(RichText)).last,
            )
            .dx;
        await tester.tap(level);
        await tester.pumpAndSettle();
        expect(rows(), before, reason: 'on at $width');
        // The label stays put: the tick's room is kept either way.
        expect(
          tester
              .getTopLeft(
                find
                    .descendant(of: level, matching: find.byType(RichText))
                    .last,
              )
              .dx,
          left,
          reason: 'label at $width',
        );
      });
    }

    testWidgets('at 2x text the chips wrap, still fill the width, and no '
        'label is cut off', (tester) async {
      await openSwap(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      final first = rectOf(tester, keys.first);
      for (final key in keys) {
        final chip = rectOf(tester, key);
        // One to a line now, each full width.
        expect(chip.left, first.left, reason: key);
        expect(chip.right, closeTo(360 - first.left, 0.5), reason: key);
        final text = tester.renderObject<RenderParagraph>(
          find
              .descendant(
                of: _inSwap(find.byKey(ValueKey(key))),
                matching: find.byType(RichText),
              )
              .last,
        );
        expect(text.didExceedMaxLines, isFalse, reason: key);
        // Not cut short or faded either: a label kept to one line is as
        // wide as its text, and one that wraps is as tall as its lines.
        if (text.softWrap) {
          expect(
            text.getMaxIntrinsicHeight(text.size.width),
            lessThanOrEqualTo(text.size.height + 0.5),
            reason: key,
          );
        } else {
          expect(
            text.size.width,
            greaterThanOrEqualTo(
              text.getMaxIntrinsicWidth(double.infinity) - 0.5,
            ),
            reason: key,
          );
        }
        final textRect = tester.getRect(
          find
              .descendant(
                of: _inSwap(find.byKey(ValueKey(key))),
                matching: find.byType(RichText),
              )
              .last,
        );
        expect(chip.contains(textRect.topLeft), isTrue, reason: key);
        expect(
          chip.contains(textRect.bottomRight - const Offset(0.5, 0.5)),
          isTrue,
          reason: key,
        );
      }
    });

    testWidgets('with More filters, Keep keeps only No repeats, full width, '
        'and the row names the moved choices but not the dances left out by '
        'id', (tester) async {
      await openSwap(tester);
      final before = rectOf(tester, 'swap-keep-type');
      await _tap(
        tester,
        _inSwap(find.byKey(const ValueKey('swap-more-filters'))),
      );
      for (final key in keys.take(3)) {
        expect(_inSwap(find.byKey(ValueKey(key))), findsNothing);
      }
      final noRepeats = rectOf(tester, 'swap-keep-not-in-program');
      expect(noRepeats.left, before.left);
      expect(noRepeats.right, closeTo(360 - before.left, 0.5));
      expect(
        _inSwap(find.byKey(const ValueKey('swap-keep-in-panels'))),
        findsOneWidget,
      );

      // The choices Keep moved into Filters are named in the row; No
      // repeats and the swapped dance, left out by id, are not criteria.
      final row = _inSwap(find.byKey(const ValueKey('criteria-row')));
      expect(row, findsOneWidget);
      final named = [
        for (final element
            in find
                .descendant(
                  of: row,
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w.key is ValueKey<String> &&
                        (w.key! as ValueKey<String>).value.startsWith(
                          'criterion-',
                        ),
                  ),
                )
                .evaluate())
          (element.widget.key! as ValueKey<String>).value,
      ];
      expect(named, isNotEmpty);
      expect(named.first, 'criterion-form-contra');
      for (final id in named) {
        expect(
          id,
          anyOf(
            'criterion-form-contra',
            startsWith('criterion-level-'),
            'criterion-formation-becketCw',
          ),
        );
      }
      expect(
        find.descendant(of: row, matching: find.text('Type: Contra')),
        findsOneWidget,
      );
      final moreChip = _inSwap(find.byKey(const ValueKey('criteria-more')));
      expect(moreChip, findsOneWidget);
      // Every moved choice is either named or counted in "+N more", as many
      // as the Filters button counts: the contra type, the levels at or
      // below Intermediate, and the formation.
      final hidden = int.parse(
        RegExp(r'\+(\d+)')
            .firstMatch(
              tester
                  .widget<Text>(
                    find.descendant(of: moreChip, matching: find.byType(Text)),
                  )
                  .data!,
            )!
            .group(1)!,
      );
      final filtersLabel = tester
          .widget<Text>(
            find.descendant(
              of: _inSwap(find.byKey(const ValueKey('picker-filters-panel'))),
              matching: find.byType(Text),
            ),
          )
          .data!;
      expect(filtersLabel, 'Filters · ${named.length + hidden}');
      expect(named.length + hidden, greaterThanOrEqualTo(3));
    });
  });
}
