// Exact-card resume in program Perform (#3084, also #3070): leaving Perform
// and coming back while the same program is open returns to the card that was
// showing, found by slot id, with its clocks, paused state and dance-start
// mark; a slot whose dance changed, or that was removed, starts its timing
// afresh and says why on the card.
//
// Time is driven by `tester.pump(Duration)` only (fake_async drives the
// screen's `package:clock`), so nothing here depends on the wall clock, the
// date, the timezone or the locale.
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart'
    show RenderParagraph, SemanticsAction, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/perform_card.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/screens/program_summary_screen.dart';
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/theme/wcag.dart';

import 'support/announcements.dart';
import 'support/fake_wakelock.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);
final _en = AppLocalizationsEn();

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  figures: [
    Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
  ],
  status: DanceStatus.active,
  createdAt: _now,
  updatedAt: _now,
);

ProgramSlot _slot(
  String id, {
  String? danceId,
  String? text,
  bool isAlt = false,
  bool timed = false,
}) => ProgramSlot(
  id: id,
  position: 0,
  danceId: danceId,
  text: text,
  isPurgedDance: false,
  isAlt: isAlt,
  walkthroughMinutes: timed ? 1 : null,
  danceMinutes: timed ? 1 : null,
);

/// [slots] renumbered in list order, as the editor saves them.
List<ProgramSlot> _ordered(List<ProgramSlot> slots) => [
  for (var i = 0; i < slots.length; i++) slots[i].copyWith(position: i),
];

Program _program(List<ProgramSlot> slots) => Program(
  id: 'p1',
  title: 'Spring Dance',
  slots: _ordered(slots),
  createdAt: _now,
  updatedAt: _now,
);

const _titles = {
  'd1': 'First Dance',
  'd2': 'Second Dance',
  'd3': 'Third Dance',
  'd4': 'Alt One',
  'd5': 'Alt Two',
};

Future<CompendiumRepositories> _seed(List<ProgramSlot> slots) async {
  final repos = openTestRepositories();
  for (final e in _titles.entries) {
    await repos.dances.create(_dance(e.key, e.value));
  }
  await repos.programs.create(_program(slots));
  return repos;
}

/// Pumps the program's summary, the screen that launches Perform and keeps
/// its resume state while the program is open.
Future<void> _pumpSummary(
  WidgetTester tester,
  CompendiumRepositories repos,
) async {
  await tester.binding.setSurfaceSize(const Size(1200, 2000));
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
      home: const ProgramSummaryScreen(programId: 'p1'),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('summary-perform')));
  await tester.pumpAndSettle();
  expect(find.byType(PerformProgramScreen), findsOneWidget);
}

Future<void> _leave(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
  await tester.pumpAndSettle();
  expect(find.byType(PerformProgramScreen), findsNothing);
}

/// Saves [slots] as the program while Perform is closed, as an edit from the
/// summary or the editor would, and lets the summary pick it up.
Future<void> _edit(
  WidgetTester tester,
  CompendiumRepositories repos,
  List<ProgramSlot> slots,
) async {
  final stored = (await repos.programs.getById('p1'))!;
  await repos.programs.update(
    stored.copyWith(slots: _ordered(slots), updatedAt: DateTime.utc(2026, 2)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pump();
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

final _alternateLine = find.byKey(const ValueKey('perform-position-alternate'));

/// The footer's position readout as a screen reader hears it: "Slot 2 of 9",
/// or, while an alternate shows, the one sentence its two lines make.
String _position(WidgetTester tester) {
  if (_alternateLine.evaluate().isEmpty) {
    return _text(tester, 'perform-position');
  }
  final semantics = tester.widget<Semantics>(
    find
        .ancestor(
          of: _alternateLine,
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label != null,
          ),
        )
        .first,
  );
  return semantics.properties.label!;
}

int _seconds(WidgetTester tester, String key) {
  final parts = _text(tester, key).split(':').map(int.parse).toList();
  return parts.fold(0, (total, part) => total * 60 + part);
}

/// The program clock and the slot timer, in seconds.
({int clock, int slot}) _timers(WidgetTester tester) => (
  clock: _seconds(tester, 'perform-clock'),
  slot: _seconds(tester, 'perform-slot-elapsed'),
);

/// The clocks keep running while Perform closes and opens again, so a running
/// resume is checked by the slot timer having kept its offset from the
/// program clock: it carried on from [before] rather than restarting.
void _expectSlotTimingKept(
  WidgetTester tester,
  ({int clock, int slot}) before,
) {
  final now = _timers(tester);
  expect(now.clock, greaterThanOrEqualTo(before.clock));
  expect(now.clock - now.slot, before.clock - before.slot);
}

/// The title on the Perform card now showing.
Finder _cardTitle(String title) =>
    find.descendant(of: find.byType(PerformCard), matching: find.text(title));

bool _marked(WidgetTester tester) => tester
    .widget<IconButton>(find.byKey(const ValueKey('perform-dance-start')))
    .isSelected!;

bool _paused(WidgetTester tester) => tester
    .widget<IconButton>(find.byKey(const ValueKey('perform-timer-pause')))
    .isSelected!;

final _notice = find.byKey(const ValueKey('perform-resume-notice'));

/// The focus node that makes the notice a keyboard stop.
FocusNode _noticeFocus(WidgetTester tester) => tester
    .widget<Focus>(
      find.byWidgetPredicate(
        (w) => w is Focus && w.focusNode?.debugLabel == 'perform-resume-notice',
      ),
    )
    .focusNode!;

ScrollPosition _noticeScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: _notice, matching: find.byType(Scrollable)),
    )
    .position;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(installFakeWakelock);

  testWidgets('a shown, marked, paused alternate comes back exactly, and '
      'nothing is written to the program', (tester) async {
    final repos = await _seed([
      _slot('s1', danceId: 'd1'),
      _slot('s2', danceId: 'd2', timed: true),
      _slot('s2a', danceId: 'd4', isAlt: true, timed: true),
      _slot('s2b', danceId: 'd5', isAlt: true, timed: true),
      _slot('s3', danceId: 'd3'),
    ]);
    await _pumpSummary(tester, repos);
    await _enter(tester);
    await _tap(tester, 'perform-next');
    await tester.pump(const Duration(seconds: 5));
    // Show alternate twice: the second alternate.
    await _tap(tester, 'perform-alt-swap');
    await _tap(tester, 'perform-alt-swap');
    expect(_cardTitle('Alt Two'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    await _tap(tester, 'perform-dance-start');
    await tester.pump(const Duration(seconds: 12));
    await _tap(tester, 'perform-timer-pause');

    final position = _position(tester);
    final clock = _text(tester, 'perform-clock');
    final slot = _text(tester, 'perform-slot-elapsed');
    final mark = _text(tester, 'perform-walkthrough-actual');
    expect(position, _en.performSlotPositionAlternate(2, 3, 2, 2));
    // On screen it is two lines: the slot, then the alternate.
    expect(_text(tester, 'perform-position'), _en.performSlotPosition(2, 3));
    expect(
      _text(tester, 'perform-position-alternate'),
      _en.performAlternatePosition(2, 2),
    );
    expect(slot, '0:42');
    final before = (await repos.programs.getById('p1'))!;

    await _leave(tester);
    await _enter(tester);

    expect(_cardTitle('Alt Two'), findsOneWidget);
    expect(_position(tester), position);
    expect(_text(tester, 'perform-clock'), clock);
    expect(_text(tester, 'perform-slot-elapsed'), slot);
    expect(_paused(tester), isTrue);
    expect(_marked(tester), isTrue);
    expect(_text(tester, 'perform-walkthrough-actual'), mark);
    expect(_notice, findsNothing);
    // Still paused: time passing changes nothing.
    await tester.pump(const Duration(seconds: 5));
    expect(_text(tester, 'perform-clock'), clock);

    // Showing an alternate stays temporary: the program is untouched.
    final after = (await repos.programs.getById('p1'))!;
    expect(after.updatedAt, before.updatedAt);
    expect(
      [for (final s in after.slots) (s.id, s.danceId, s.isAlt, s.position)],
      [for (final s in before.slots) (s.id, s.danceId, s.isAlt, s.position)],
    );

    // Previous / Show alternate / Next still work from the resumed card.
    await _tap(tester, 'perform-alt-swap');
    expect(_cardTitle('Second Dance'), findsOneWidget);
    expect(_position(tester), _en.performSlotPosition(2, 3));
    expect(_alternateLine, findsNothing);
  });

  testWidgets('coming back to a slot that shows an alternate announces the '
      'alternate, as the footer shows it', (tester) async {
    final announcements = recordAnnouncements();
    final repos = await _seed([
      _slot('s1', danceId: 'd1'),
      _slot('s2', danceId: 'd2'),
      _slot('s2a', danceId: 'd4', isAlt: true),
      _slot('s3', danceId: 'd3'),
    ]);
    await _pumpSummary(tester, repos);
    await _enter(tester);
    await _tap(tester, 'perform-next');
    await _tap(tester, 'perform-alt-swap');
    await _tap(tester, 'perform-next');
    announcements.clear();
    await _tap(tester, 'perform-prev');
    final label = _en.performSlotPositionAlternate(2, 3, 1, 1);
    expect(_position(tester), label);
    expect(announcements, [label]);
  });

  testWidgets('the primary card resumes by slot id after a reorder made '
      'between entries, with its timing', (tester) async {
    final s1 = _slot('s1', danceId: 'd1');
    final s2 = _slot('s2', danceId: 'd2');
    final s3 = _slot('s3', danceId: 'd3');
    final repos = await _seed([s1, s2, s3]);
    await _pumpSummary(tester, repos);
    await _enter(tester);
    await tester.pump(const Duration(seconds: 4));
    await _tap(tester, 'perform-next');
    await tester.pump(const Duration(seconds: 20));
    final before = _timers(tester);
    expect(before.slot, 20);
    await _leave(tester);

    await _edit(tester, repos, [s2, s1, s3]);
    await _enter(tester);

    expect(_position(tester), _en.performSlotPosition(1, 3));
    expect(_cardTitle('Second Dance'), findsOneWidget);
    _expectSlotTimingKept(tester, before);
    expect(_notice, findsNothing);
  });

  testWidgets('with the same dance in two slots, resume picks the slot that '
      'was showing', (tester) async {
    final s1 = _slot('s1', danceId: 'd1');
    final s2 = _slot('s2', danceId: 'd2');
    final s3 = _slot('s3', danceId: 'd1');
    final repos = await _seed([s1, s2, s3]);
    await _pumpSummary(tester, repos);
    await _enter(tester);
    await tester.pump(const Duration(seconds: 15));
    // Slot 2 then back, so the slot timer differs from the program clock.
    await _tap(tester, 'perform-next');
    await tester.pump(const Duration(seconds: 5));
    await _tap(tester, 'perform-prev');
    await tester.pump(const Duration(seconds: 9));
    final before = _timers(tester);
    expect(before.slot, 9);
    await _leave(tester);

    // s1 moves to the end; s3, with the same dance, comes before it.
    await _edit(tester, repos, [s2, s3, s1]);
    await _enter(tester);

    expect(_position(tester), _en.performSlotPosition(3, 3));
    expect(_cardTitle('First Dance'), findsOneWidget);
    _expectSlotTimingKept(tester, before);
  });

  testWidgets('a dance replaced under the same slot id restarts the slot '
      'timer and drops the mark, keeps the program clock, and says so once', (
    tester,
  ) async {
    final announcements = recordAnnouncements();
    final s1 = _slot('s1', danceId: 'd1');
    final s2 = _slot('s2', danceId: 'd2', timed: true);
    final repos = await _seed([s1, s2]);
    await _pumpSummary(tester, repos);
    await _enter(tester);
    await tester.pump(const Duration(seconds: 3));
    await _tap(tester, 'perform-next');
    await tester.pump(const Duration(seconds: 30));
    await _tap(tester, 'perform-dance-start');
    await tester.pump(const Duration(seconds: 10));
    await _tap(tester, 'perform-timer-pause');
    final clock = _text(tester, 'perform-clock');
    await _leave(tester);

    // The editor's Replace keeps the slot id and changes the dance.
    await _edit(tester, repos, [s1, _slot('s2', danceId: 'd3', timed: true)]);
    announcements.clear();
    await _enter(tester);

    final message = _en.performResumeDanceChanged(2);
    expect(_position(tester), _en.performSlotPosition(2, 2));
    expect(_cardTitle('Third Dance'), findsOneWidget);
    expect(_text(tester, 'perform-slot-elapsed'), '0:00');
    expect(_text(tester, 'perform-clock'), clock);
    expect(_marked(tester), isFalse);
    expect(
      find.byKey(const ValueKey('perform-walkthrough-actual')),
      findsNothing,
    );
    expect(
      find.descendant(of: _notice, matching: find.text(message)),
      findsOneWidget,
    );
    expect(announcements.where((m) => m == message), hasLength(1));

    // Announced once only, and the notice stays without a tap.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(announcements.where((m) => m == message), hasLength(1));
    expect(_notice, findsOneWidget);

    // It belongs to that card: moving on clears it, and coming back to the
    // same card later does not bring it back.
    await _tap(tester, 'perform-prev');
    expect(_notice, findsNothing);
    await _tap(tester, 'perform-next');
    expect(_notice, findsNothing);
    await _leave(tester);
    await _enter(tester);
    expect(_notice, findsNothing);
  });

  testWidgets('a text card resumes by slot id, and a changed text restarts '
      'its timer with a notice', (tester) async {
    final s1 = _slot('s1', danceId: 'd1');
    final s2 = _slot('s2', text: 'Announcements');
    final s3 = _slot('s3', danceId: 'd2');
    final repos = await _seed([s1, s2, s3]);
    await _pumpSummary(tester, repos);
    await _enter(tester);
    await tester.pump(const Duration(seconds: 7));
    await _tap(tester, 'perform-next');
    await tester.pump(const Duration(seconds: 25));
    // Paused, so the fresh timer after the second edit reads exactly 0:00.
    await _tap(tester, 'perform-timer-pause');
    final before = _timers(tester);
    await _leave(tester);

    await _edit(tester, repos, [s2, s1, s3]);
    await _enter(tester);
    expect(_position(tester), _en.performSlotPosition(1, 3));
    expect(find.text('Announcements'), findsOneWidget);
    _expectSlotTimingKept(tester, before);
    expect(_notice, findsNothing);
    await _leave(tester);

    await _edit(tester, repos, [_slot('s2', text: 'Raffle'), s1, s3]);
    await _enter(tester);
    expect(_position(tester), _en.performSlotPosition(1, 3));
    expect(find.text('Raffle'), findsOneWidget);
    expect(_text(tester, 'perform-slot-elapsed'), '0:00');
    expect(
      find.descendant(
        of: _notice,
        matching: find.text(_en.performResumeSlotChanged(1)),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a removed slot opens the nearest surviving position with '
      'fresh timing and a notice', (tester) async {
    final announcements = recordAnnouncements();
    final s1 = _slot('s1', danceId: 'd1');
    final s2 = _slot('s2', danceId: 'd2', timed: true);
    final s3 = _slot('s3', danceId: 'd3');
    final repos = await _seed([s1, s2, s3]);
    await _pumpSummary(tester, repos);
    await _enter(tester);
    await tester.pump(const Duration(seconds: 6));
    await _tap(tester, 'perform-next');
    await tester.pump(const Duration(seconds: 30));
    await _tap(tester, 'perform-dance-start');
    await tester.pump(const Duration(seconds: 4));
    await _tap(tester, 'perform-timer-pause');
    final clock = _text(tester, 'perform-clock');
    await _leave(tester);

    await _edit(tester, repos, [s1, s3]);
    announcements.clear();
    await _enter(tester);

    final message = _en.performResumeSlotRemoved(2);
    expect(_position(tester), _en.performSlotPosition(2, 2));
    expect(_cardTitle('Third Dance'), findsOneWidget);
    expect(_text(tester, 'perform-slot-elapsed'), '0:00');
    expect(_text(tester, 'perform-clock'), clock);
    expect(
      find.descendant(of: _notice, matching: find.text(message)),
      findsOneWidget,
    );
    expect(announcements.where((m) => m == message), hasLength(1));
  });

  testWidgets('a removed alternate falls back to its own slot, not the '
      'position number', (tester) async {
    final s1 = _slot('s1', danceId: 'd1');
    final s2 = _slot('s2', danceId: 'd2');
    final s2a = _slot('s2a', danceId: 'd4', isAlt: true);
    final s3 = _slot('s3', danceId: 'd3');
    final repos = await _seed([s1, s2, s2a, s3]);
    await _pumpSummary(tester, repos);
    await _enter(tester);
    await tester.pump(const Duration(seconds: 2));
    await _tap(tester, 'perform-next');
    await _tap(tester, 'perform-alt-swap');
    await tester.pump(const Duration(seconds: 20));
    await _tap(tester, 'perform-timer-pause');
    await _leave(tester);

    // The alternate goes, and a slot is inserted before its group.
    final s0 = _slot('s0', danceId: 'd5');
    await _edit(tester, repos, [s0, s1, s2, s3]);
    await _enter(tester);

    expect(_position(tester), _en.performSlotPosition(3, 4));
    expect(_cardTitle('Second Dance'), findsOneWidget);
    expect(_text(tester, 'perform-slot-elapsed'), '0:00');
    expect(
      find.descendant(
        of: _notice,
        matching: find.text(_en.performResumeSlotRemoved(3)),
      ),
      findsOneWidget,
    );
  });

  group('direct entry', () {
    Future<void> pumpScreen(
      WidgetTester tester, {
      required Program program,
      required PerformResumeState resume,
      Size size = const Size(1200, 2000),
      double textScale = 1,
    }) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      for (final e in _titles.entries) {
        await repos.dances.create(_dance(e.key, e.value));
      }
      final data = await CollectionData.load(repos);
      final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: ActiveDialectScope(notifier: notifier, child: child!),
            ),
          ),
          home: PerformProgramScreen(
            program: program,
            data: data,
            renderer: FigureRenderer(contraTaxonomy),
            initialGroup: resume.groupIndex,
            initialElapsedSeconds: resume.elapsedSeconds,
            initialSlotStartSeconds: resume.slotStartSeconds,
            initialPaused: resume.paused,
            initialWalkthroughEndedAtSlotSeconds:
                resume.walkthroughEndedAtSlotSeconds,
            initialWalkthroughEndedSlotId: resume.walkthroughEndedSlotId,
            initialSlotId: resume.slotId,
            initialSlotContent: resume.slotContent,
            initialPrimarySlotId: resume.primarySlotId,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('an emptied program shows the existing no-slots screen', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        program: _program(const []),
        resume: PerformResumeState(
          groupIndex: 1,
          elapsedSeconds: 90,
          slotStartSeconds: 30,
          paused: true,
          walkthroughEndedAtSlotSeconds: 10,
          walkthroughEndedSlotId: 's2',
          slotId: 's2',
          slotContent: performSlotContent(_slot('s2', danceId: 'd2')),
          primarySlotId: 's2',
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text(_en.performNoSlots), findsOneWidget);
      expect(_notice, findsNothing);
    });

    testWidgets('a mark never moves to another slot, even one with the same '
        'dance', (tester) async {
      // The mark was set on s1; the resume opens on s3, which shows the same
      // dance. The mark stays with s1.
      await pumpScreen(
        tester,
        program: _program([
          _slot('s1', danceId: 'd1', timed: true),
          _slot('s3', danceId: 'd1', timed: true),
        ]),
        resume: PerformResumeState(
          groupIndex: 1,
          elapsedSeconds: 60,
          slotStartSeconds: 20,
          paused: true,
          walkthroughEndedAtSlotSeconds: 15,
          walkthroughEndedSlotId: 's1',
          slotId: 's3',
          slotContent: performSlotContent(_slot('s3', danceId: 'd1')),
          primarySlotId: 's3',
        ),
      );
      expect(_position(tester), _en.performSlotPosition(2, 2));
      expect(_text(tester, 'perform-slot-elapsed'), '0:40');
      expect(_marked(tester), isFalse);
    });

    testWidgets('at 2× text on a 360 dp phone the alternate position line and '
        'the notice fit without clipping', (tester) async {
      await pumpScreen(
        tester,
        size: const Size(360, 740),
        textScale: 2,
        program: _program([
          _slot('s1', danceId: 'd1'),
          _slot('s2', danceId: 'd2'),
          _slot('s2a', danceId: 'd4', isAlt: true),
          _slot('s2b', danceId: 'd3', isAlt: true),
          for (var i = 3; i <= 9; i++) _slot('s$i', danceId: 'd1'),
        ]),
        resume: PerformResumeState(
          groupIndex: 1,
          elapsedSeconds: 2530,
          slotStartSeconds: 2140,
          paused: true,
          slotId: 's2b',
          // It showed Alt Two when Perform was left; it now shows Third Dance.
          slotContent: performSlotContent(_slot('s2b', danceId: 'd5')),
          primarySlotId: 's2',
        ),
      );
      expect(tester.takeException(), isNull);
      final screen = Offset.zero & const Size(360, 740);

      expect(_position(tester), _en.performSlotPositionAlternate(2, 9, 2, 2));
      final bar = tester.getRect(find.byType(BottomAppBar));
      for (final line in [
        find.byKey(const ValueKey('perform-position')),
        _alternateLine,
      ]) {
        final rect = tester.getRect(line);
        expect(bar.contains(rect.topLeft), isTrue);
        expect(bar.contains(rect.bottomRight), isTrue);
      }
      // Neither line is squeezed below the timing line under it: as one long
      // line, the alternate's readout scaled to a third of its height.
      final clockHeight = tester
          .getRect(find.byKey(const ValueKey('perform-clock')))
          .height;
      expect(
        tester.getRect(find.byKey(const ValueKey('perform-position'))).height,
        greaterThan(clockHeight * 1.5),
      );
      expect(tester.getRect(_alternateLine).height, greaterThan(clockHeight));

      final noticeText = find.descendant(
        of: _notice,
        matching: find.text(_en.performResumeDanceChanged(2)),
      );
      expect(noticeText, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(noticeText);
      // It wraps onto several lines rather than running off the card.
      final fontSize = tester.widget<Text>(noticeText).style!.fontSize!;
      expect(paragraph.size.height, greaterThan(fontSize * 2 * 2));
      // The banner is drawn in the notice colours, with its 1 dp border.
      final colors = performResumeNoticeColors(AppColorSchemes.highContrast);
      final decoration =
          tester.widget<DecoratedBox>(_notice).decoration as BoxDecoration;
      expect(decoration.color, colors.fill);
      expect(decoration.border, Border.all(color: colors.border));
      final noticeRect = tester.getRect(_notice);
      expect(screen.contains(noticeRect.topLeft), isTrue);
      expect(screen.contains(noticeRect.bottomRight), isTrue);
      // The card keeps most of the area between the bars …
      final top = tester.getRect(find.byType(AppBar)).bottom;
      final area = bar.top - top;
      expect(noticeRect.height, lessThanOrEqualTo(area * 0.4 + 0.5));
      expect(
        tester.getRect(find.byType(PerformCard)).height,
        greaterThanOrEqualTo(area * 0.5),
      );
      // A screen reader gets the whole sentence as one node, not just what is
      // visible, and switch access gets the scroll view's scroll action.
      final semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel(_en.performResumeDanceChanged(2)),
        findsOneWidget,
      );
      // The scroll view's node is the text's nearest ancestor with a scroll
      // action ("scroll up" moves the content up, showing what is below).
      SemanticsNode? node = tester.getSemantics(noticeText);
      while (node != null &&
          !node.getSemanticsData().hasAction(SemanticsAction.scrollUp)) {
        node = node.parent;
      }
      expect(node, isNotNull, reason: 'no scroll action above the notice');
      semantics.dispose();

      // A keyboard user can reach it and scroll it with ↓ and Page Down; the
      // card and the position stay put.
      final focus = _noticeFocus(tester);
      expect(focus.canRequestFocus, isTrue);
      expect(focus.skipTraversal, isFalse);
      focus.requestFocus();
      await tester.pump();
      expect(_noticeScroll(tester).pixels, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_noticeScroll(tester).pixels, greaterThan(0));
      for (var i = 0; i < 10; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      }
      await tester.pump();
      expect(
        _noticeScroll(tester).pixels,
        _noticeScroll(tester).maxScrollExtent,
      );
      // Pressing on past the end keeps the caller on this card.
      expect(_position(tester), _en.performSlotPositionAlternate(2, 9, 2, 2));
      expect(_notice, findsOneWidget);
      for (var i = 0; i < 10; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      }
      await tester.pump();
      expect(_noticeScroll(tester).pixels, 0);

      // … and the rest of the notice scrolls into view, not cut off.
      final scroll = find.descendant(
        of: _notice,
        matching: find.byType(Scrollable),
      );
      await tester.drag(scroll, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(noticeText).bottom,
        lessThanOrEqualTo(noticeRect.bottom),
      );

      // Leaving the card from the focused notice (→) drops the notice and
      // hands focus back to the screen, whose keys keep moving between slots,
      // not to the toolbar button that had focus before it.
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byKey(const ValueKey('perform-program-exit')),
            matching: find.byType(Icon),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      _noticeFocus(tester).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_notice, findsNothing);
      expect(_position(tester), _en.performSlotPosition(3, 9));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_position(tester), _en.performSlotPosition(4, 9));
    });

    testWidgets('at 1× the notice fits, does not scroll and is no focus '
        'stop', (tester) async {
      await pumpScreen(
        tester,
        size: const Size(360, 740),
        program: _program([
          _slot('s1', danceId: 'd1'),
          _slot('s2', danceId: 'd2'),
        ]),
        resume: PerformResumeState(
          groupIndex: 1,
          elapsedSeconds: 100,
          slotStartSeconds: 40,
          paused: true,
          slotId: 's2',
          slotContent: performSlotContent(_slot('s2', danceId: 'd5')),
          primarySlotId: 's2',
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_notice, findsOneWidget);
      expect(_noticeScroll(tester).maxScrollExtent, 0);
      expect(_noticeFocus(tester).canRequestFocus, isFalse);
      expect(_noticeFocus(tester).skipTraversal, isTrue);
    });
  });

  test('the notice reads at AA in every built-in palette and the stage '
      'theme', () {
    final schemes = {
      'stage (high contrast)': AppColorSchemes.highContrast,
      'system light': AppColorSchemes.light,
      'system dark': AppColorSchemes.dark,
      for (final selection in AppThemeSelection.values)
        selection.name: ?selection.scheme,
    };
    expect(schemes.length, greaterThan(30));
    for (final MapEntry(key: name, value: scheme) in schemes.entries) {
      final colors = performResumeNoticeColors(scheme);
      // Text and the info icon share the foreground.
      expect(
        Wcag.contrastRatio(colors.foreground, colors.fill),
        greaterThanOrEqualTo(Wcag.aaText),
        reason: '$name: notice text',
      );
      // The border marks the banner's edge on the card area.
      expect(
        Wcag.contrastRatio(colors.border, scheme.surface),
        greaterThanOrEqualTo(Wcag.aaNonText),
        reason: '$name: notice border on the surface',
      );
      // The app's focus ring, drawn outside the banner with a gap, against
      // the surface round it.
      final ring = AppThemeExtension.fromColorScheme(
        scheme,
        highContrast: scheme == AppColorSchemes.highContrast,
      ).focusRing;
      expect(
        Wcag.contrastRatio(ring, scheme.surface),
        greaterThanOrEqualTo(Wcag.aaNonText),
        reason: '$name: focus ring on the surface',
      );
    }
  });
}
