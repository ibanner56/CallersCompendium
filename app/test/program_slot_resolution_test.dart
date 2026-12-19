import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_app/src/widgets/program_matrix_table.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'support/real_fonts.dart';

final _now = DateTime.utc(2026, 1, 1);

Dance _dance(String id, String title, {List<Figure> figures = const []}) =>
    Dance(
      id: id,
      title: title,
      figures: figures,
      status: DanceStatus.active,
      createdAt: _now,
      updatedAt: _now,
    );

Future<void> _pumpEditor(
  WidgetTester tester,
  CompendiumRepositories repos, {
  Size size = const Size(1200, 2400),
  Locale? locale,
  double textScale = 1,
  ThemeData? theme,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      locale: locale,
      theme: theme,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: dialect,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
      home: ProgramEditorScreen(programId: 'p1', onSaved: (_) {}),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _createProgram(
  CompendiumRepositories repos,
  List<ProgramSlot> slots,
) => repos.programs.create(
  Program(
    id: 'p1',
    title: 'Barn Dance',
    status: ProgramStatus.draft,
    slots: slots,
    createdAt: _now,
    updatedAt: _now,
  ),
);

/// The ordinal column of every slot row, top to bottom.
List<String> _ordinals(WidgetTester tester, int count) => [
  for (var i = 0; i < count; i++)
    tester.widget<Text>(find.byKey(ValueKey('slot-$i-ordinal'))).data!,
];

/// The messages of the accessibility events in [_events], read when used.
class _Announcements {
  _Announcements(this._events);
  final List<Map<Object?, Object?>> _events;

  List<Object?> get messages => _events
      .map((e) => e['data'])
      .whereType<Map<Object?, Object?>>()
      .map((data) => data['message'])
      .toList();
}

/// Records every accessibility announcement made while the test runs.
_Announcements _recordAnnouncements() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final events = <Map<Object?, Object?>>[];
  messenger.setMockMessageHandler(SystemChannels.accessibility.name, (
    ByteData? message,
  ) async {
    final decoded = SystemChannels.accessibility.codec.decodeMessage(message);
    if (decoded is Map) events.add(decoded.cast());
    return null;
  });
  addTearDown(
    () => messenger.setMockMessageHandler(
      SystemChannels.accessibility.name,
      null,
    ),
  );
  return _Announcements(events);
}

/// The program builder resolves every slot the way Perform does (GIG-11),
/// counts and numbers dances the way the set list does (GIG-10), promotes an
/// alternate when its primary is cut (LIFE-10), and moves a primary with its
/// alternates. Kept out of
/// `program_editor_screen_test.dart` so it cannot conflict with other edits to
/// that file.
void main() {
  group('a dance in Recently deleted (GIG-11)', () {
    testWidgets('keeps its title in the slot list, marked as deleted, with no '
        'preview or details', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance('d1', 'Gone Dance'));
      await _createProgram(repos, [
        ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
      ]);
      await repos.dances.softDelete('d1', at: _now);

      await _pumpEditor(tester, repos);

      expect(find.text('Gone Dance (deleted dance)'), findsOneWidget);
      expect(find.byKey(const ValueKey('slot-0-view-details')), findsNothing);
    });

    testWidgets('keeps its figures in the matrix', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          'd1',
          'Gone Dance',
          figures: [
            Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
          ],
        ),
      );
      await _createProgram(repos, [
        ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
      ]);
      await repos.dances.softDelete('d1', at: _now);

      await _pumpEditor(tester, repos);
      await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
      await tester.pumpAndSettle();

      final matrix = tester
          .widget<ProgramMatrixTable>(find.byType(ProgramMatrixTable))
          .matrix;
      expect(matrix.rows.single.title, 'Gone Dance (deleted dance)');
      expect(matrix.rows.single.presentMoveIds, isNotEmpty);
    });
  });

  testWidgets('the slot heading counts planned dances and the break is '
      'unnumbered (GIG-10)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Petronella'));
    await repos.dances.create(_dance('d2', 'Chorus Jig'));
    await _createProgram(repos, [
      ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
      ProgramSlot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
      ProgramSlot(id: 's3', position: 2, text: Program.breakSlotText),
      ProgramSlot(id: 's4', position: 3, text: 'Waltz'),
      ProgramSlot(id: 's5', position: 4, danceId: 'd2'),
    ]);

    await _pumpEditor(tester, repos);

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('program-slots-dance-count')))
          .data,
      // Numbered 1 to 3, and named: two dances and the waltz note (#3121 P4).
      '2 dances · 1 note',
    );
    expect(_ordinals(tester, 5), ['1', 'ALT', '', '2', '3']);
  });

  // #3121 P4: the longer count ("12 danses · 2 notes") must wrap under the
  // Slots heading at 2x text on a phone rather than overflow the row.
  testWidgets('the slot heading and its count fit at 2x text in French on a '
      '360dp phone', (tester) async {
    await loadBundledFonts(tester);
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Petronella'));
    await _createProgram(repos, [
      for (var i = 0; i < 12; i++)
        ProgramSlot(id: 'd$i', position: i, danceId: 'd1'),
      ProgramSlot(id: 'n1', position: 12, text: 'Valse'),
      ProgramSlot(id: 'n2', position: 13, text: 'Annonces'),
    ]);
    await _pumpEditor(
      tester,
      repos,
      size: const Size(360, 2400),
      locale: const Locale('fr'),
      textScale: 2,
      theme: AppTheme.light,
    );
    // The app bar's actions overflow at this size already, before #3121; that
    // is not this row. No other row may overflow.
    tester.takeException();
    final overflowing = [
      for (final e in find.byWidgetPredicate((w) => w is Flex).evaluate())
        if (e.renderObject?.toStringShort().contains('OVERFLOWING') ?? false) e,
    ];
    for (final e in overflowing) {
      expect(
        find.ancestor(
          of: find.byElementPredicate((x) => x == e),
          matching: find.byType(AppBar),
        ),
        findsOneWidget,
        reason: 'a row outside the app bar overflows',
      );
    }
    final count = find.byKey(const ValueKey('program-slots-dance-count'));
    expect(tester.getRect(count).right, lessThanOrEqualTo(360));
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('program-slots-dance-count')))
          .data,
      '12 danses · 2 notes',
    );
  });

  testWidgets('the matrix toggles show their state (UX7-3d)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Petronella'));
    await _createProgram(repos, [
      ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
    ]);

    await _pumpEditor(tester, repos);
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();

    IconButton toggle(String key) =>
        tester.widget<IconButton>(find.byKey(ValueKey(key)));
    const alternates = 'program-matrix-toggle-alternates';
    const phrases = 'program-matrix-toggle-phrases';
    // Alternates are shown and phrases hidden by default.
    expect(toggle(alternates).isSelected, isTrue);
    expect(toggle(phrases).isSelected, isFalse);
    expect(toggle(alternates).selectedIcon, isNotNull);
    expect(toggle(phrases).selectedIcon, isNotNull);

    await tester.tap(find.byKey(const ValueKey(alternates)));
    await tester.tap(find.byKey(const ValueKey(phrases)));
    await tester.pumpAndSettle();

    expect(toggle(alternates).isSelected, isFalse);
    expect(toggle(phrases).isSelected, isTrue);
  });

  group('cutting a primary promotes its first alternate (LIFE-10); moving one '
      'takes its alternates with it', () {
    Future<void> seed(CompendiumRepositories repos) async {
      await repos.dances.create(_dance('d1', 'Petronella'));
      await repos.dances.create(_dance('d2', 'Chorus Jig'));
      await repos.dances.create(_dance('d3', 'Rory O\'More'));
      await repos.dances.create(_dance('d4', 'Hull\'s Victory'));
      await _createProgram(repos, [
        ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
        ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
        ProgramSlot(id: 's3', position: 2, danceId: 'd3', isAlt: true),
        ProgramSlot(id: 's4', position: 3, danceId: 'd4'),
      ]);
    }

    testWidgets('cut', (tester) async {
      final announcements = _recordAnnouncements();
      final repos = openTestRepositories();
      await seed(repos);
      await _pumpEditor(tester, repos);
      expect(_ordinals(tester, 4), ['1', '2', 'ALT', '3']);

      await tester.tap(find.byKey(const ValueKey('slot-1-remove')));
      await tester.pumpAndSettle();

      // Rory O'More takes Chorus Jig's place instead of becoming an
      // alternate of Petronella.
      expect(_ordinals(tester, 3), ['1', '2', '3']);
      expect(
        announcements.messages,
        contains('Removed Chorus Jig. Rory O\'More takes its place.'),
      );
    });

    testWidgets('moving down takes the alternates along', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance('d1', 'Petronella'));
      await repos.dances.create(_dance('d2', 'Chorus Jig'));
      await repos.dances.create(_dance('d3', 'Rory O\'More'));
      await repos.dances.create(_dance('d4', 'Hull\'s Victory'));
      await _createProgram(repos, [
        ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
        ProgramSlot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
        ProgramSlot(id: 's3', position: 2, danceId: 'd3', isAlt: true),
        ProgramSlot(id: 's4', position: 3, danceId: 'd4'),
      ]);
      await _pumpEditor(tester, repos);
      expect(_ordinals(tester, 4), ['1', 'ALT', 'ALT', '2']);

      await tester.tap(find.byKey(const ValueKey('slot-0-move-down')));
      await tester.pumpAndSettle();

      // Petronella moves below Hull's Victory with both its alternates.
      expect(_ordinals(tester, 4), ['1', '2', 'ALT', 'ALT']);
      double top(String id) =>
          tester.getTopLeft(find.byKey(ValueKey('slot-$id'))).dy;
      expect(top('s4'), lessThan(top('s1')));
      expect(top('s1'), lessThan(top('s2')));
      expect(top('s2'), lessThan(top('s3')));
    });

    testWidgets('move', (tester) async {
      final announcements = _recordAnnouncements();
      final repos = openTestRepositories();
      await seed(repos);
      await _pumpEditor(tester, repos);

      await tester.tap(find.byKey(const ValueKey('slot-1-move-up')));
      await tester.pumpAndSettle();

      // Chorus Jig moves above Petronella with Rory O'More still its
      // alternate, and nothing is promoted.
      expect(_ordinals(tester, 4), ['1', 'ALT', '2', '3']);
      double top(String id) =>
          tester.getTopLeft(find.byKey(ValueKey('slot-$id'))).dy;
      expect(top('s2'), lessThan(top('s3')));
      expect(top('s3'), lessThan(top('s1')));
      expect(announcements.messages, contains('Slot moved up.'));
      expect(
        announcements.messages.where((m) => '$m'.contains('takes its place')),
        isEmpty,
      );
    });
  });
}
