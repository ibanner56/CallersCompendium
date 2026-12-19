import 'dart:ui' show PlatformDispatcher;

import 'package:intl/intl.dart' show DateFormat;
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_app/src/data/date_format_scope.dart';
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/display_defaults.dart'
    show kDefaultProgramCallerKey;
import 'package:compendium_app/src/data/regional_formats.dart';
import 'package:compendium_app/src/screens/dance_detail/calling_history_section.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// The System date format (PLAT-12): the device locale's numeric date.
String _systemDate(DateTime d) =>
    DateFormat.yMd(PlatformDispatcher.instance.locale.toString()).format(d);

/// Tests for the app's first reactive read (issue #768).
///
/// The load-bearing one is "a program-side write with NO refresh scope mounted
/// updates the section": before this conversion the calling history was correct
/// only when a mutation site remembered to bump `ProgramsRefreshScope`, and
/// seven places did not. These tests mount the section with no scope at all, so
/// the only thing that can make them pass is the database telling the widget.
void main() {
  drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final now = DateTime.utc(2026, 1, 1);

  Dance dance(String id, String title) =>
      Dance(id: id, title: title, createdAt: now, updatedAt: now);

  Program program({
    required String id,
    required String title,
    List<ProgramSlot> slots = const [],
    String? venue,
    String? venueId,
    DateTime? updatedAt,
    DateTime? eventDate,
    String? caller,
  }) => Program(
    id: id,
    title: title,
    eventDate: eventDate,
    caller: caller,
    venue: venue,
    venueId: venueId,
    slots: slots,
    createdAt: now,
    updatedAt: updatedAt ?? now,
  );

  Future<void> pumpSection(
    WidgetTester tester,
    CompendiumRepositories repos, {
    bool performedOnly = false,
    bool requireEventDate = false,
    int venueCallCount = 3,
    bool trackAllCallers = true,
    ValueChanged<String>? onOpenProgram,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        // Deliberately no app-level refresh scopes: the
        // section must stay correct without any broadcast channel at all.
        home: Scaffold(
          body: SingleChildScrollView(
            child: CallingHistorySection(
              repositories: repos,
              danceId: 'd1',
              performedOnly: performedOnly,
              requireEventDate: requireEventDate,
              trackAllCallers: trackAllCallers,
              venueCallCount: venueCallCount,
              onOpenProgram: onOpenProgram ?? (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder historyRows() => find.byWidgetPredicate(
    (w) =>
        w is CallingHistoryRow ||
        (w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('calling-history-') &&
            (w.key! as ValueKey<String>).value != 'calling-history-empty'),
  );

  testWidgets('renders the empty state for a dance never called', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));

    await pumpSection(tester, repos);

    expect(find.byKey(const ValueKey('calling-history-empty')), findsOne);
  });

  // Issue #3116 (audit F1): "Not yet included in any program" is a claim
  // about the data. It is true only when no live program contains the dance;
  // when programs do, but the calling history settings in force count none of
  // them, the section says that instead. One test per rule that can do it.
  group('empty state follows the settings in force (#3116)', () {
    final noneCounts = find.byKey(
      const ValueKey('calling-history-none-counts'),
    );
    final neverIncluded = find.byKey(const ValueKey('calling-history-empty'));
    const noneCountsText =
        "In 1 program, but it doesn't count under your calling history "
        'settings. About calling history explains why.';

    testWidgets('no program at all: not yet included in any program', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.dances.create(dance('d2', 'Chorus Jig'));
      // A program without this dance must not make it "uncounted".
      await repos.programs.create(
        program(
          id: 'p-other',
          title: 'Other',
          slots: [ProgramSlot(id: 's-other', position: 0, danceId: 'd2')],
        ),
      );

      await pumpSection(tester, repos);

      expect(neverIncluded, findsOne);
      expect(find.text('Not yet included in any program.'), findsOne);
      expect(noneCounts, findsNothing);
    });

    testWidgets('a deleted program does not count as including the dance', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Gone',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      await repos.programs.softDelete('p1', at: now);

      await pumpSection(tester, repos);

      expect(neverIncluded, findsOne);
      expect(noneCounts, findsNothing);
    });

    testWidgets('only an unmarked alternate, with default settings', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1', isAlt: true),
          ],
        ),
      );

      await pumpSection(tester, repos);

      expect(neverIncluded, findsNothing);
      expect(noneCounts, findsOne);
      expect(find.text(noneCountsText), findsOne);
    });

    testWidgets('unmarked slot while Require "mark performed" is on', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );

      await pumpSection(tester, repos, performedOnly: true);

      expect(neverIncluded, findsNothing);
      expect(find.text(noneCountsText), findsOne);
    });

    testWidgets('undated program while Require an event date is on', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );

      await pumpSection(tester, repos, requireEventDate: true);

      expect(neverIncluded, findsNothing);
      expect(find.text(noneCountsText), findsOne);
    });

    testWidgets("another caller's program while caller scope is on", (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.settings.set(kDefaultProgramCallerKey, 'Test caller');
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          caller: 'Someone else',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      await repos.programs.create(
        program(
          id: 'p2',
          title: 'Spring Fling',
          caller: 'Another caller',
          slots: [
            ProgramSlot(id: 's2', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's3', position: 1, danceId: 'd1'),
          ],
        ),
      );

      await pumpSection(tester, repos, trackAllCallers: false);

      expect(neverIncluded, findsNothing);
      // Two programs, counted once each however many slots hold the dance.
      expect(
        find.text(
          'In 2 programs, but none of them counts under your calling '
          'history settings. About calling history explains why.',
        ),
        findsOne,
      );
    });

    testWidgets('deleting the last program that holds the dance updates it', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1', isAlt: true),
          ],
        ),
      );

      await pumpSection(tester, repos);
      expect(noneCounts, findsOne);

      // No refresh scope is mounted: only the stream can deliver this.
      await repos.programs.softDelete('p1', at: now);
      await tester.pumpAndSettle();

      expect(noneCounts, findsNothing);
      expect(neverIncluded, findsOne);
    });

    testWidgets('the message wraps at 2x text at 320 dp in every locale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1', isAlt: true),
          ],
        ),
      );
      for (final locale in AppLocalizations.supportedLocales) {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 900),
                textScaler: TextScaler.linear(2),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: CallingHistorySection(
                    repositories: repos,
                    danceId: 'd1',
                    performedOnly: false,
                    trackAllCallers: true,
                    onOpenProgram: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(noneCounts, findsOne, reason: '$locale');
        final text = tester.widget<Text>(
          find.descendant(of: noneCounts, matching: find.byType(Text)),
        );
        // Wrapping, not clipping: no line limit and no ellipsis.
        expect(text.maxLines, isNull, reason: '$locale');
        expect(text.overflow, isNot(TextOverflow.ellipsis), reason: '$locale');
        expect(tester.takeException(), isNull, reason: '$locale');
      }
    });

    testWidgets('turning the gate off replaces the message with the rows', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );

      await pumpSection(tester, repos, performedOnly: true);
      expect(noneCounts, findsOne);

      await pumpSection(tester, repos);
      expect(noneCounts, findsNothing);
      expect(find.byKey(const ValueKey('calling-history-s1')), findsOne);
    });
  });

  testWidgets('renders the programs that include the dance', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Autumn Ball',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );

    await pumpSection(tester, repos);

    expect(find.byKey(const ValueKey('calling-history-s1')), findsOne);
    expect(find.text('Autumn Ball'), findsOne);
    expect(find.byKey(const ValueKey('calling-history-empty')), findsNothing);
  });

  testWidgets(
    'a program-side write with NO refresh scope mounted updates the section',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));

      await pumpSection(tester, repos);
      expect(find.byKey(const ValueKey('calling-history-empty')), findsOne);

      // The write the seven gaps in #768 were all shaped like: made somewhere
      // else entirely, with nothing telling this widget about it.
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      await tester.pumpAndSettle();

      expect(historyRows(), findsOne);
      expect(find.text('Autumn Ball'), findsOne);
      expect(find.byKey(const ValueKey('calling-history-empty')), findsNothing);
    },
  );

  testWidgets('deleting the program removes its row from the section', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Autumn Ball',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    await pumpSection(tester, repos);
    expect(historyRows(), findsOne);

    // A soft delete writes only the `programs` row — the case a `readsFrom`
    // set missing that table drops silently.
    await repos.programs.softDelete('p1', at: DateTime.utc(2026, 2));
    await tester.pumpAndSettle();

    expect(historyRows(), findsNothing);
    expect(find.byKey(const ValueKey('calling-history-empty')), findsOne);
  });

  testWidgets('renaming the program updates its row', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Autumn Ball',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    await pumpSection(tester, repos);
    expect(find.text('Autumn Ball'), findsOne);

    await repos.programs.update(
      program(
        id: 'p1',
        title: 'Autumn Ball (rescheduled)',
        updatedAt: DateTime.utc(2026, 2),
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Autumn Ball (rescheduled)'), findsOne);
    expect(find.text('Autumn Ball'), findsNothing);
  });

  testWidgets('performedOnly restricts the section to performed slots', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Autumn Ball',
        slots: [
          ProgramSlot(
            id: 's-performed',
            position: 0,
            danceId: 'd1',
            performedAt: DateTime.utc(2026, 10, 3, 20),
          ),
        ],
      ),
    );
    await repos.programs.create(
      program(
        id: 'p2',
        title: 'Spring Fling',
        slots: [ProgramSlot(id: 's-planned', position: 0, danceId: 'd1')],
      ),
    );

    await pumpSection(tester, repos, performedOnly: true);

    expect(find.byKey(const ValueKey('calling-history-s-performed')), findsOne);
    expect(
      find.byKey(const ValueKey('calling-history-s-planned')),
      findsNothing,
    );
  });

  testWidgets('flipping requireEventDate re-queries and drops undated programs '
      '(F6)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Autumn Ball',
        eventDate: DateTime.utc(2026, 10, 3),
        slots: [ProgramSlot(id: 's-dated', position: 0, danceId: 'd1')],
      ),
    );
    await repos.programs.create(
      program(
        id: 'p2',
        title: 'Copy of Autumn Ball',
        slots: [ProgramSlot(id: 's-undated', position: 0, danceId: 'd1')],
      ),
    );

    await pumpSection(tester, repos);
    expect(find.byKey(const ValueKey('calling-history-s-dated')), findsOne);
    expect(find.byKey(const ValueKey('calling-history-s-undated')), findsOne);

    await pumpSection(tester, repos, requireEventDate: true);
    expect(find.byKey(const ValueKey('calling-history-s-dated')), findsOne);
    expect(
      find.byKey(const ValueKey('calling-history-s-undated')),
      findsNothing,
    );
  });

  testWidgets(
    'resolves venue labels per program (linked name, else free text)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      final grange = Venue(
        id: 'grange-hall',
        name: 'Grange Hall',
        city: 'Nelson',
      );
      await repos.venues.upsert(grange);
      await repos.programs.create(
        program(
          id: 'p-linked',
          title: 'Autumn Ball',
          venueId: 'grange-hall',
          slots: [ProgramSlot(id: 's-linked', position: 0, danceId: 'd1')],
        ),
      );
      await repos.programs.create(
        program(
          id: 'p-freetext',
          title: 'Spring Fling',
          venue: 'Town Hall',
          slots: [ProgramSlot(id: 's-freetext', position: 0, danceId: 'd1')],
        ),
      );

      await pumpSection(tester, repos);

      final linked = tester.widget<CallingHistoryRow>(
        find.byKey(const ValueKey('calling-history-s-linked')),
      );
      final freeText = tester.widget<CallingHistoryRow>(
        find.byKey(const ValueKey('calling-history-s-freetext')),
      );
      expect(linked.venueLabel, grange.displayName);
      expect(freeText.venueLabel, 'Town Hall');
    },
  );

  testWidgets('summarizes repeated venues in count and label order', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.venues.upsert(
      Venue(id: 'zulu', name: 'Zulu Hall', city: 'Nelson'),
    );
    await repos.venues.upsert(
      Venue(id: 'alpha', name: 'Alpha Hall', city: 'Nelson'),
    );
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'One',
        venueId: 'zulu',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd1'),
        ],
      ),
    );
    await repos.programs.create(
      program(
        id: 'p2',
        title: 'Two',
        venueId: 'alpha',
        slots: [ProgramSlot(id: 's3', position: 0, danceId: 'd1')],
      ),
    );
    await repos.programs.create(
      program(
        id: 'p3',
        title: 'Three',
        venue: '  town   hall ',
        slots: [
          ProgramSlot(id: 's4', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's5', position: 1, danceId: 'd1'),
        ],
      ),
    );

    await pumpSection(tester, repos);

    final summary = find.byKey(
      const ValueKey('venue-call-count-summary-content'),
    );
    expect(summary, findsOneWidget);
    final text = tester.widget<Column>(
      find.descendant(of: summary, matching: find.byType(Column)),
    );
    expect(
      text.children.whereType<Text>().map((child) => child.data),
      containsAllInOrder([
        'Called 2 times at town hall',
        'Called 2 times at Zulu Hall, Nelson',
      ]),
    );
    expect(find.text('Called 1 time at Alpha Hall'), findsNothing);
  });

  group('a program that holds the dance more than once (#3122 P6)', () {
    // Maintainer ruling 2026-12-19: one row per program, "×N" only when N>1.
    // N is the program's appearances that count toward the calling history
    // under the settings in force, with no mark line: "Just report the ones
    // which count for that users calling history, don't try to qualify or
    // elaborate." The totals are unchanged: the venue summary still counts
    // every counted slot, so collapsing the rows must not collapse the
    // arithmetic.
    Future<void> seed(
      CompendiumRepositories repos, {
      required List<DateTime?> marks,
    }) async {
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          venue: 'Town Hall',
          eventDate: DateTime.utc(2026, 10, 3),
          slots: [
            for (var i = 0; i < marks.length; i++)
              ProgramSlot(
                id: 's${i + 1}',
                position: i,
                danceId: 'd1',
                performedAt: marks[i],
              ),
          ],
        ),
      );
      await repos.programs.create(
        program(
          id: 'p2',
          title: 'Spring Social',
          venue: 'Town Hall',
          eventDate: DateTime.utc(2026, 4, 3),
          slots: [ProgramSlot(id: 't1', position: 0, danceId: 'd1')],
        ),
      );
    }

    final marked = DateTime.utc(2026, 10, 3);

    testWidgets('shows one row with ×N, and the venue count still counts '
        'every slot', (tester) async {
      final repos = openTestRepositories();
      await seed(repos, marks: [marked, null, marked]);

      await pumpSection(tester, repos);

      expect(historyRows(), findsNWidgets(2));
      expect(find.text('Autumn Ball'), findsOneWidget);
      expect(find.text('×3'), findsOneWidget);
      // A program that holds the dance once carries no ×1.
      expect(find.text('×1'), findsNothing);
      expect(find.text('Called 4 times at Town Hall'), findsOneWidget);
    });

    /// Any form of the mark line a row once carried.
    Finder markLine() => find.textContaining(
      RegExp(r'^(Not marked performed|Marked performed|\d+ of \d+ marked)'),
    );

    testWidgets('with Require "mark performed" off, ×N counts every slot and '
        'the row says nothing about marks', (tester) async {
      final repos = openTestRepositories();
      await seed(repos, marks: [marked, null, marked]);

      await pumpSection(tester, repos);

      final row = find.ancestor(
        of: find.text('Autumn Ball'),
        matching: find.byType(CallingHistoryRow),
      );
      expect(
        find.descendant(of: row, matching: find.text('×3')),
        findsOneWidget,
      );
      expect(find.descendant(of: row, matching: markLine()), findsNothing);
    });

    testWidgets('with Require "mark performed" on, ×N counts only the marked '
        'slots and the row says nothing about marks', (tester) async {
      final repos = openTestRepositories();
      await seed(repos, marks: [marked, null, marked]);

      await pumpSection(tester, repos, performedOnly: true);

      // Spring Social's only slot is unmarked, so it does not count: no row,
      // as for any program that does not count.
      expect(historyRows(), findsOneWidget);
      expect(find.text('Spring Social'), findsNothing);
      expect(find.text('×2'), findsOneWidget);
      expect(find.text('×3'), findsNothing);
      expect(markLine(), findsNothing);
      // The total is the same counted slots.
      expect(find.text('Called 2 times at Town Hall'), findsOneWidget);
    });

    testWidgets('with Require "mark performed" on, one counted slot of three '
        'shows no ×N', (tester) async {
      final repos = openTestRepositories();
      await seed(repos, marks: [null, marked, null]);

      await pumpSection(tester, repos, performedOnly: true);

      expect(historyRows(), findsOneWidget);
      expect(find.text('Autumn Ball'), findsOneWidget);
      expect(find.textContaining('×'), findsNothing);
      expect(markLine(), findsNothing);
    });

    testWidgets('a row whose slots are all marked, or none, says nothing '
        'about marks', (tester) async {
      final repos = openTestRepositories();
      await seed(repos, marks: [marked, marked]);

      await pumpSection(tester, repos);

      expect(historyRows(), findsNWidgets(2));
      expect(find.textContaining('marked performed'), findsNothing);
      expect(find.textContaining('Marked performed'), findsNothing);
      expect(find.text('×2'), findsOneWidget);
    });

    testWidgets('an undated program shows the date of its marked slot', (
      tester,
    ) async {
      // Undated, a marked slot is dated when it was marked and an unmarked
      // one when the program was last edited, which sorts first. The row
      // dates the program by its call, not by the later edit.
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          updatedAt: DateTime.utc(2026, 10, 9, 12),
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(
              id: 's2',
              position: 1,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 10, 3, 12),
            ),
          ],
        ),
      );

      await pumpSection(tester, repos);

      expect(historyRows(), findsOneWidget);
      expect(find.textContaining('Marked date: '), findsOneWidget);
      expect(find.textContaining('Program last edited: '), findsNothing);
      expect(find.text('×2'), findsOneWidget);
      expect(find.textContaining('marked performed'), findsNothing);
    });

    testWidgets('a collapsed row sits where the date it shows puts it', (
      tester,
    ) async {
      // P is undated: its unmarked slot is dated by the later edit and sorts
      // first, but the row shows the marked slot's earlier date, so it must
      // sit after Q, whose event date falls between the two.
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.programs.create(
        program(
          id: 'p',
          title: 'Undated',
          updatedAt: DateTime.utc(2026, 12, 1, 12),
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(
              id: 's2',
              position: 1,
              danceId: 'd1',
              performedAt: DateTime.utc(2025, 1, 1, 12),
            ),
          ],
        ),
      );
      await repos.programs.create(
        program(
          id: 'q',
          title: 'Dated',
          eventDate: DateTime.utc(2026, 6, 1),
          slots: [ProgramSlot(id: 't1', position: 0, danceId: 'd1')],
        ),
      );

      await pumpSection(tester, repos);

      expect(
        tester
            .widgetList<CallingHistoryRow>(find.byType(CallingHistoryRow))
            .map((row) => row.record.programId),
        ['q', 'p'],
      );
    });

    testWidgets('a screen reader hears the program once, with its count', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final repos = openTestRepositories();
      await seed(repos, marks: [marked, null, marked]);

      await pumpSection(tester, repos);

      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^Open program: Autumn Ball, 3 counted appearances, '
            r'Event date: [^,]+, Town Hall$',
          ),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  testWidgets('setting zero hides only the venue summary', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Repeated venue',
        venue: 'Town Hall',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd1'),
        ],
      ),
    );

    await pumpSection(tester, repos, venueCallCount: 0);

    expect(
      find.byKey(const ValueKey('venue-call-count-summary')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('calling-history-s1')), findsOneWidget);
  });

  testWidgets(
    'does not read the venue catalogue for a history that links no venue',
    (tester) async {
      // Regression guard for a perf regression this section nearly shipped: the
      // one-shot load it replaced paid for `venues.listAll()` only when some
      // record carried a venueId, and loading it unconditionally would add that
      // query to opening any dance — including the common case of a dance with
      // no calling history at all.
      final counter = _VenueSelectCounter();
      final db = openWidgetTestDatabase(
        executor: NativeDatabase.memory().interceptWith(counter),
        closeOnTearDown: false,
      );
      addTearDown(db.close);
      final repos = CompendiumRepositories(db, contraTaxonomy);
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.venues.upsert(
        Venue(id: 'grange-hall', name: 'Grange Hall', city: 'Nelson'),
      );
      // A program with a free-text venue only: rendered from the record itself,
      // so the catalogue is not needed to label it.
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          venue: 'Town Hall',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      counter.reset();

      await pumpSection(tester, repos);
      expect(historyRows(), findsOne);

      expect(
        counter.count,
        0,
        reason: 'no record links a venue, so the catalogue is not needed',
      );
    },
  );

  testWidgets('reads the venue catalogue once a record links a venue', (
    tester,
  ) async {
    final counter = _VenueSelectCounter();
    final db = openWidgetTestDatabase(
      executor: NativeDatabase.memory().interceptWith(counter),
      closeOnTearDown: false,
    );
    addTearDown(db.close);
    final repos = CompendiumRepositories(db, contraTaxonomy);
    final grange = Venue(
      id: 'grange-hall',
      name: 'Grange Hall',
      city: 'Nelson',
    );
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.venues.upsert(grange);
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Autumn Ball',
        venueId: 'grange-hall',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    counter.reset();

    await pumpSection(tester, repos);

    final row = tester.widget<CallingHistoryRow>(
      find.byKey(const ValueKey('calling-history-s1')),
    );
    expect(row.venueLabel, grange.displayName);
    expect(counter.count, 1, reason: 'read once, then cached');
  });

  testWidgets('does not carry the venue cache across a database swap', (
    tester,
  ) async {
    // Two databases that use the SAME venue id for different venues — which
    // is what makes the cache dangerous rather than merely stale: the id
    // resolves, so the "already resolved" check would skip the reload and the
    // row would keep rendering the first database's name.
    Future<CompendiumRepositories> build(String venueName) async {
      final repos = openTestRepositories();
      await repos.dances.create(dance('d1', 'Petronella'));
      await repos.venues.upsert(
        Venue(id: 'shared-id', name: venueName, city: 'Nelson'),
      );
      await repos.programs.create(
        program(
          id: 'p1',
          title: 'Autumn Ball',
          venueId: 'shared-id',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      return repos;
    }

    final first = await build('Grange Hall');
    final second = await build('Town Hall');

    Widget sectionFor(CompendiumRepositories repos) => MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: CallingHistorySection(
            repositories: repos,
            danceId: 'd1',
            performedOnly: false,
            trackAllCallers: true,
            onOpenProgram: (_) {},
          ),
        ),
      ),
    );

    await tester.pumpWidget(sectionFor(first));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CallingHistoryRow>(
            find.byKey(const ValueKey('calling-history-s1')),
          )
          .venueLabel,
      contains('Grange Hall'),
    );

    // Same widget position, different database: the State is reused, so the
    // cache would survive unless it is cleared.
    await tester.pumpWidget(sectionFor(second));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<CallingHistoryRow>(
            find.byKey(const ValueKey('calling-history-s1')),
          )
          .venueLabel,
      contains('Town Hall'),
      reason:
          'the venue id is only meaningful within one database, so the cache '
          'must not answer for the new one',
    );
  });

  testWidgets('says so when the query fails, rather than "never called"', (
    tester,
  ) async {
    // A failed read used to render the empty state, which is a claim about the
    // data: it tells the caller this dance has never been called.
    final failing = _FailingSelects();
    final db = openWidgetTestDatabase(
      executor: NativeDatabase.memory().interceptWith(failing),
      closeOnTearDown: false,
    );
    addTearDown(db.close);
    final repos = CompendiumRepositories(db, contraTaxonomy);
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Autumn Ball',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    failing.failCallingHistory = true;

    await pumpSection(tester, repos);

    expect(find.byKey(const ValueKey('calling-history-error')), findsOne);
    expect(
      find.byKey(const ValueKey('calling-history-empty')),
      findsNothing,
      reason: 'the dance HAS been called; the read is what failed',
    );
  });

  testWidgets('half-calling stats appear with the history, not a beat later', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('d1', 'Petronella'));
    await repos.dances.create(dance('d2', 'Chase the Squirrel'));

    await pumpSection(tester, repos);
    expect(find.byKey(const ValueKey('half-calling-stats')), findsNothing);

    await repos.programs.create(
      program(
        id: 'p1',
        title: 'Autumn Ball',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 'b1', position: 1, text: Program.breakSlotText),
          ProgramSlot(id: 's2', position: 2, danceId: 'd2'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(historyRows(), findsOne);
    expect(
      find.byKey(const ValueKey('half-calling-stats')),
      findsOne,
      reason:
          'the stats ride the history stream, so they must land in the same '
          'rebuild rather than one emit behind it',
    );
  });

  // performedAt and programUpdatedAt are instants stored in UTC; eventDate is
  // a calendar date stored as UTC midnight. A row must show the local day of
  // an instant, or a dance called at 22:30 in New York (02:30Z) reads as the
  // next day. A host in UTC (a by-hand run; CI and preflight run at UTC-10)
  // would see the two agree, so the conversion is swapped for New York's
  // (UTC-4 in October) to make the row discriminate on any host.
  // Status -> Performed stamps each slot with the program's event date, a
  // calendar date at UTC midnight (#356). It must render as that date, not
  // converted to the previous evening west of UTC (GIG-2). The conversion is
  // swapped for New York's so the test discriminates on a UTC host; on a
  // host behind UTC (CI and preflight run at UTC-10, or by hand with
  // `TZ=America/New_York`) it also exercises the real `toLocal`.
  testWidgets('a stamp copied from the event date shows that calendar date', (
    tester,
  ) async {
    final previous = callingHistoryToLocal;
    callingHistoryToLocal = (instant) {
      final ny = instant.subtract(const Duration(hours: 4));
      return DateTime(ny.year, ny.month, ny.day, ny.hour, ny.minute);
    };
    addTearDown(() => callingHistoryToLocal = previous);
    final eventDate = DateTime.utc(2026, 10, 24);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: CallingHistoryRow(
            record: DanceCallingRecord(
              slotId: 's1',
              programId: 'p1',
              programTitle: 'Autumn Ball',
              programUpdatedAt: DateTime.utc(2026, 10, 25, 14),
              eventDate: eventDate,
              performedAt: eventDate,
            ),
          ),
        ),
      ),
    );
    expect(
      find.textContaining(_systemDate(DateTime(2026, 10, 24))),
      findsOneWidget,
    );
    expect(
      find.textContaining(_systemDate(DateTime(2026, 10, 23))),
      findsNothing,
    );
  });

  // GIG-2 (maintainer decision 2026-10-29): a dated program's row shows its
  // event date whenever the slot was marked. Before, only a stamp within five
  // minutes of the event date did; one tapped later showed the tap's day.
  test('callingHistoryDisplayDate shows the event date of a dated program, '
      'whenever its slot was marked performed', () {
    final eventDate = DateTime.utc(2026, 10, 24);
    DanceCallingRecord marked(DateTime performedAt) => DanceCallingRecord(
      slotId: 's1',
      programId: 'p1',
      programTitle: 'T',
      programUpdatedAt: performedAt,
      eventDate: eventDate,
      performedAt: performedAt,
    );
    for (final performedAt in [
      // Copied from the event date by Status -> Performed (#356).
      eventDate,
      // A re-stamp, bumped a second past the event date per used second.
      eventDate.add(const Duration(seconds: 2)),
      // Marked past midnight during the dance, in New York.
      DateTime.utc(2026, 10, 25, 4, 30),
      // Marked with Mark all performed on the Monday after.
      DateTime.utc(2026, 10, 26, 13),
    ]) {
      expect(
        callingHistoryDisplayDate(marked(performedAt)),
        eventDate,
        reason: 'stamp $performedAt',
      );
    }
  });

  // FIND-1: the call date has a SQL form (`callingHistoryDateSql`) and two
  // Dart forms. The core test `called_filter_scopes_test.dart` pins the SQL
  // against [DanceCallingRecord.effectiveDate]; this pins the detail page's
  // display date against it, so editing either Dart copy alone fails a test.
  // The recency date is a window date, not a display date: it is pinned against
  // its own SQL there (`callingHistoryRecencyDateSql` and `recencyDate`).
  test('callingHistoryDisplayDate picks the same date as effectiveDate, for '
      'every combination of dates', () {
    final previous = callingHistoryToLocal;
    // West of UTC, so a converted instant cannot pass for an unconverted one.
    callingHistoryToLocal = (instant) =>
        instant.subtract(const Duration(hours: 5)).copyWith(isUtc: false);
    addTearDown(() => callingHistoryToLocal = previous);
    final eventDate = DateTime.utc(2026, 9, 5);
    final performedAt = DateTime.utc(2026, 9, 7, 21, 30);
    final updatedAt = DateTime.utc(2026, 10, 1, 9);
    for (final event in [eventDate, null]) {
      for (final performed in [performedAt, null]) {
        final record = DanceCallingRecord(
          slotId: 's',
          programId: 'p',
          programTitle: 'T',
          programUpdatedAt: updatedAt,
          eventDate: event,
          performedAt: performed,
        );
        final reason = 'event $event, performed $performed';
        expect(
          callingHistoryDisplayDate(record),
          record.eventDate ?? callingHistoryToLocal(record.effectiveDate),
          reason: reason,
        );
      }
    }
  });

  testWidgets('a slot marked performed days later shows the event date', (
    tester,
  ) async {
    final previous = callingHistoryToLocal;
    callingHistoryToLocal = (instant) {
      final ny = instant.subtract(const Duration(hours: 4));
      return DateTime(ny.year, ny.month, ny.day, ny.hour, ny.minute);
    };
    addTearDown(() => callingHistoryToLocal = previous);
    final monday = DateTime.utc(2026, 10, 26, 13);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: CallingHistoryRow(
            record: DanceCallingRecord(
              slotId: 's1',
              programId: 'p1',
              programTitle: 'Autumn Ball',
              programUpdatedAt: monday,
              eventDate: DateTime.utc(2026, 10, 24),
              performedAt: monday,
            ),
          ),
        ),
      ),
    );
    expect(
      find.textContaining(_systemDate(DateTime(2026, 10, 24))),
      findsOneWidget,
    );
    expect(
      find.textContaining(_systemDate(DateTime(2026, 10, 26))),
      findsNothing,
    );
  });

  // A row names where its date comes from, and nothing more about marks
  // (maintainer ruling 2026-12-19: "don't try to qualify or elaborate").
  testWidgets('history names each date source, with no mark line', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final previous = callingHistoryToLocal;
    callingHistoryToLocal = (instant) =>
        instant.subtract(const Duration(hours: 4));
    addTearDown(() => callingHistoryToLocal = previous);
    final format = ValueNotifier<DateFormatSetting>(
      DateFormatSetting(DateFormatPref.dmy),
    );
    addTearDown(format.dispose);
    final event = DateTime.utc(2026, 10, 24);
    final mark = DateTime.utc(2026, 10, 27, 2);
    final edit = DateTime.utc(2026, 10, 29, 2);
    for (final hasEvent in [true, false]) {
      for (final hasMark in [true, false]) {
        final dateLabel = hasEvent
            ? 'Event date: 24/10/2026'
            : hasMark
            ? 'Marked date: 26/10/2026'
            : 'Program last edited: 28/10/2026';
        String? opened;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: DateFormatScope(
              notifier: format,
              child: Scaffold(
                body: CallingHistoryRow(
                  record: DanceCallingRecord(
                    slotId: 's1',
                    programId: 'p1',
                    programTitle: 'Autumn Ball',
                    programUpdatedAt: edit,
                    eventDate: hasEvent ? event : null,
                    performedAt: hasMark ? mark : null,
                    venue: 'Town Hall',
                  ),
                  onTap: () => opened = 'p1',
                ),
              ),
            ),
          ),
        );
        expect(find.text('$dateLabel · Town Hall'), findsOneWidget);
        expect(find.textContaining('arked performed'), findsNothing);
        expect(
          find.bySemanticsLabel(
            'Open program: Autumn Ball, $dateLabel, Town Hall',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Autumn Ball'));
        expect(opened, 'p1');
      }
    }
    semantics.dispose();
  });

  testWidgets(
    'evidence labels preserve slots, alternate gates and caller scope',
    (tester) async {
      final repos = openTestRepositories();
      addTearDown(repos.db.close);
      await repos.ensureMigrated();
      await repos.dances.create(dance('d1', 'Chorus Jig'));
      await repos.settings.set(kDefaultProgramCallerKey, ' Test caller ');
      final marked = DateTime.utc(2026, 10, 27);
      await repos.programs.create(
        program(
          id: 'dated',
          title: 'Dated',
          eventDate: DateTime.utc(2026, 10, 24),
          slots: [
            ProgramSlot(id: 'primary', position: 0, danceId: 'd1'),
            ProgramSlot(
              id: 'repeat',
              position: 1,
              danceId: 'd1',
              performedAt: marked,
            ),
            ProgramSlot(
              id: 'marked-alt',
              position: 2,
              danceId: 'd1',
              isAlt: true,
              performedAt: marked,
            ),
            ProgramSlot(
              id: 'unmarked-alt',
              position: 3,
              danceId: 'd1',
              isAlt: true,
            ),
          ],
        ).copyWith(caller: 'test CALLER'),
      );
      await repos.programs.create(
        program(
          id: 'undated',
          title: 'Undated',
          slots: [ProgramSlot(id: 'unattributed', position: 0, danceId: 'd1')],
        ),
      );
      await repos.programs.create(
        program(
          id: 'other',
          title: 'Other caller',
          eventDate: DateTime.utc(2026, 10, 24),
          slots: [
            ProgramSlot(
              id: 'other-caller',
              position: 0,
              danceId: 'd1',
              performedAt: marked,
            ),
          ],
        ).copyWith(caller: 'Someone else'),
      );
      final counts = (await repos.programs.countByDance(
        callerFilter: 'Test caller',
      ))['d1']!;
      for (final performedOnly in [false, true]) {
        for (final requireDate in [false, true]) {
          String? opened;
          await pumpSection(
            tester,
            repos,
            performedOnly: performedOnly,
            requireEventDate: requireDate,
            trackAllCallers: false,
            onOpenProgram: (id) => opened = id,
          );
          final expected = {
            if (!performedOnly) 'primary',
            'repeat',
            'marked-alt',
            if (!performedOnly && !requireDate) 'unattributed',
          };
          // One row per program (#3122 P6, maintainer ruling 2026-12-19),
          // whose slot count still counts every slot the rules let in, so the
          // rows add up to the same total the Collection's ×N shows.
          final rows = tester
              .widgetList<CallingHistoryRow>(find.byType(CallingHistoryRow))
              .toList();
          final slotsByProgram = {
            for (final row in rows) row.record.programId: row.slotCount,
          };
          expect(slotsByProgram, {
            'dated':
                expected.length - (expected.contains('unattributed') ? 1 : 0),
            if (expected.contains('unattributed')) 'undated': 1,
          });
          expect(
            counts.countFor(performedOnly, requireEventDate: requireDate),
            expected.length,
          );
          expect(
            rows.fold<int>(0, (sum, row) => sum + row.slotCount),
            expected.length,
          );
          expect(find.text('Other caller'), findsNothing);
          await tester.tap(find.text('Dated'));
          expect(opened, 'dated');
        }
      }
      await pumpSection(tester, repos);
      expect(find.text('Other caller'), findsOneWidget);
    },
  );

  testWidgets(
    'About calling history explains evidence without changing marks',
    (tester) async {
      final repos = openTestRepositories();
      addTearDown(repos.db.close);
      await repos.ensureMigrated();
      await pumpSection(tester, repos);
      await tester.tap(find.byKey(const ValueKey('about-calling-history')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('not confirmed performances'), findsOneWidget);
      expect(
        find.textContaining('does not add or remove marks'),
        findsOneWidget,
      );
      expect(find.text('Calling history settings'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(await repos.programs.countByDance(), isEmpty);
    },
  );

  // Issue #3116 (audit F2): the advice to turn the setting on must not show
  // while it is already on; the dialog says it is on instead.
  for (final performedOnly in [false, true]) {
    testWidgets('About calling history advice matches Require "mark '
        'performed" ($performedOnly) (#3116)', (tester) async {
      final repos = openTestRepositories();
      addTearDown(repos.db.close);
      await repos.ensureMigrated();
      await pumpSection(tester, repos, performedOnly: performedOnly);
      await tester.tap(find.byKey(const ValueKey('about-calling-history')));
      await tester.pumpAndSettle();
      final turnOn = find.textContaining('To count only marked slots, turn on');
      final isOn = find.textContaining(
        'Require "mark performed" for calling history is on',
      );
      expect(turnOn, performedOnly ? findsNothing : findsOneWidget);
      expect(isOn, performedOnly ? findsOneWidget : findsNothing);
      // Either way the dialog says marks are not changed by the setting.
      expect(
        find.textContaining('does not add or remove marks'),
        findsOneWidget,
      );
    });
  }

  testWidgets(
    'history evidence and help wrap at enlarged text in every locale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      addTearDown(repos.db.close);
      await repos.ensureMigrated();
      await repos.dances.create(dance('d1', 'Chorus Jig'));
      await repos.programs.create(
        program(
          id: 'p1',
          title:
              'A long program title that must wrap without losing its evidence',
          venue: 'A long venue name that must wrap too',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      for (final locale in AppLocalizations.supportedLocales) {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: CallingHistorySection(
                  repositories: repos,
                  danceId: 'd1',
                  performedOnly: false,
                  trackAllCallers: true,
                  onOpenProgram: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CallingHistoryRow), findsOneWidget);
        expect(tester.takeException(), isNull, reason: locale.toLanguageTag());
      }
    },
  );

  testWidgets('a row renders its date per the Date format setting', (
    tester,
  ) async {
    final notifier = ValueNotifier<DateFormatSetting>(
      DateFormatSetting(DateFormatPref.dmy),
    );
    addTearDown(notifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: DateFormatScope(
          notifier: notifier,
          child: Scaffold(
            body: CallingHistoryRow(
              record: DanceCallingRecord(
                slotId: 's1',
                programId: 'p1',
                programTitle: 'Autumn Ball',
                programUpdatedAt: DateTime.utc(2026, 10, 25),
                eventDate: DateTime.utc(2026, 10, 24),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('24/10/2026'), findsOneWidget);
  });

  testWidgets('a row shows the local day it was performed, not the UTC day', (
    tester,
  ) async {
    final previous = callingHistoryToLocal;
    callingHistoryToLocal = (instant) {
      final ny = instant.subtract(const Duration(hours: 4));
      return DateTime(ny.year, ny.month, ny.day, ny.hour, ny.minute);
    };
    addTearDown(() => callingHistoryToLocal = previous);
    final instant = DateTime.utc(2026, 10, 4, 2, 30);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: CallingHistoryRow(
            record: DanceCallingRecord(
              slotId: 's1',
              programId: 'p1',
              programTitle: 'Autumn Ball',
              programUpdatedAt: instant,
              performedAt: instant,
            ),
          ),
        ),
      ),
    );
    expect(
      find.textContaining(_systemDate(DateTime(2026, 10, 3))),
      findsOneWidget,
    );
    expect(
      find.textContaining(_systemDate(DateTime(2026, 10, 4))),
      findsNothing,
    );
  });

  group('callingHistoryDisplayDate', () {
    final instant = DateTime.utc(2026, 10, 4, 2, 30);
    DanceCallingRecord record({DateTime? performedAt, DateTime? eventDate}) =>
        DanceCallingRecord(
          slotId: 's1',
          programId: 'p1',
          programTitle: 'Autumn Ball',
          programUpdatedAt: instant,
          performedAt: performedAt,
          eventDate: eventDate,
        );

    test('shows a performed or last-updated instant in local time', () {
      for (final r in [record(performedAt: instant), record()]) {
        final shown = callingHistoryDisplayDate(r);
        expect(shown.isUtc, isFalse);
        expect(shown, instant.toLocal());
      }
    });

    test('shows a calendar event date as stored', () {
      final day = DateTime.utc(2026, 10, 4);
      final shown = callingHistoryDisplayDate(record(eventDate: day));
      expect(shown, day);
      expect(shown.isUtc, isTrue);
    });
  });
}

/// Counts reads of the venue catalogue, so a test can assert the section pays
/// for it only when a calling-history record actually links a venue.
class _VenueSelectCounter extends drift.QueryInterceptor {
  int count = 0;

  void reset() => count = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (statement.contains('FROM "venues"')) count++;
    return executor.runSelect(statement, args);
  }
}

/// Fails the calling-history query on demand, so the section can be observed
/// with a broken read rather than an empty one.
class _FailingSelects extends drift.QueryInterceptor {
  bool failCallingHistory = false;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (failCallingHistory && statement.contains('AS slot_id')) {
      return Future.error(StateError('injected calling-history read failure'));
    }
    return executor.runSelect(statement, args);
  }
}
